`ifndef DRIVER_SV
`define DRIVER_SV

import accelerator_pkg::*;

class driver;
    virtual compute_if.DRV vif;
    mailbox #(compute_txn) gen2drv;

    function new(virtual compute_if.DRV vif, mailbox #(compute_txn) gen2drv);
        this.vif     = vif;
        this.gen2drv = gen2drv;
    endfunction

    // Reset DUT and drive all stimulus signals to safe idle defaults
    task reset_dut();
        @(vif.drv_cb);
        vif.drv_cb.rst            <= 1'b1;
        vif.drv_cb.wr_en          <= 1'b0;
        vif.drv_cb.wr_target      <= TARGET_B;
        vif.drv_cb.wr_addr        <= '0;
        vif.drv_cb.wr_data        <= '0;
        vif.drv_cb.start_tile     <= 1'b0;
        vif.drv_cb.rd_bank        <= 1'b0;
        vif.drv_cb.a_tile_id      <= '0;
        vif.drv_cb.b_tile_id      <= '0;
        vif.drv_cb.c_tile_id      <= '0;
        vif.drv_cb.clear_accum    <= 1'b0;
        vif.drv_cb.is_last_k      <= 1'b0;
        vif.drv_cb.relu_enable    <= 1'b0;
        vif.drv_cb.valid_m        <= 3'd0;
        vif.drv_cb.valid_n        <= 3'd0;
        vif.drv_cb.valid_k        <= 3'd0;
        vif.drv_cb.host_c_rd_en   <= 1'b0;
        vif.drv_cb.host_c_rd_addr <= '0;

        repeat (5) @(vif.drv_cb);
        vif.drv_cb.rst <= 1'b0;
        @(vif.drv_cb);
        $display("[DRV] Reset complete at t=%0t", $time);
    endtask

    // Write one 128-bit tile into a_cache or b_cache
    task drive_write_tile(buf_target_e target, logic [8:0] addr, logic [127:0] data);
        @(vif.drv_cb);
        vif.drv_cb.wr_en     <= 1'b1;
        vif.drv_cb.wr_target <= target;
        vif.drv_cb.wr_addr   <= addr;
        vif.drv_cb.wr_data   <= data;

        @(vif.drv_cb);
        vif.drv_cb.wr_en     <= 1'b0;
    endtask

    // Execute one complete tile transaction
    task drive_txn(compute_txn tr);
        // 1. Load B (weights) and A (activations) into BRAM ping-pong bank
        drive_write_tile(TARGET_B, {tr.rd_bank, tr.b_tile_id}, tr.B_packed);
        drive_write_tile(TARGET_A, {tr.rd_bank, tr.a_tile_id}, tr.A_packed);

        // 2. Ensure DUT is idle before pulsing start_tile
        while (vif.drv_cb.busy) begin
            @(vif.drv_cb);
        end
        $display("[%0t] [DRV] %s: pulsing start_tile", $time, tr.tag);

        // 3. Drive configuration and pulse start_tile for 1 cycle
        @(vif.drv_cb);
        vif.drv_cb.rd_bank     <= tr.rd_bank;
        vif.drv_cb.a_tile_id   <= tr.a_tile_id;
        vif.drv_cb.b_tile_id   <= tr.b_tile_id;
        vif.drv_cb.c_tile_id   <= tr.c_tile_id;
        vif.drv_cb.clear_accum <= tr.clear_accum;
        vif.drv_cb.is_last_k   <= tr.is_last_k;
        vif.drv_cb.relu_enable <= tr.relu_enable;
        vif.drv_cb.valid_m     <= tr.valid_m;
        vif.drv_cb.valid_n     <= tr.valid_n;
        vif.drv_cb.valid_k     <= tr.valid_k;
        vif.drv_cb.start_tile  <= 1'b1;

        @(vif.drv_cb);
        vif.drv_cb.start_tile  <= 1'b0;

        // 4. Wait for output_manager to finish writing c_cache
        do begin
            @(vif.drv_cb);
        end while (!vif.drv_cb.ST_DONE);
        $display("[%0t] [DRV] %s: saw ST_DONE", $time, tr.tag);

        // Allow 2 idle cycles so accum_busy is low and monitor is ready for readout
        repeat (2) @(vif.drv_cb);

        // 5. Read back all 16 INT32 entries from c_cache when is_last_k == 1
        if (tr.is_last_k) begin
            for (int idx = 0; idx < 16; idx++) begin
                @(vif.drv_cb);
                vif.drv_cb.host_c_rd_en   <= 1'b1;
                vif.drv_cb.host_c_rd_addr <= {tr.c_tile_id, idx[3:0]};
            end
            @(vif.drv_cb);
            vif.drv_cb.host_c_rd_en <= 1'b0;
        end
    endtask

    // Main loop
    task run();
        compute_txn tr;
        forever begin
            gen2drv.get(tr);
            tr.display("[DRV] Driving");
            drive_txn(tr);
        end
    endtask

endclass : driver

`endif // DRIVER_SV