`ifndef MONITOR_SV
`define MONITOR_SV

import accelerator_pkg::*;

class monitor;
    virtual compute_if.MON vif;
    mailbox #(compute_txn) mon2scb;

    // Shadow copies of a_cache / b_cache and c_cache readouts
    logic [127:0] shadow_a [0:511];
    logic [127:0] shadow_b [0:511];
    acc_t         shadow_c [32][4][4];

    function new(virtual compute_if.MON vif, mailbox #(compute_txn) mon2scb);
        this.vif     = vif;
        this.mon2scb = mon2scb;
        for (int i = 0; i < 512; i++) begin
            shadow_a[i] = '0;
            shadow_b[i] = '0;
        end
        for (int t = 0; t < 32; t++) begin
            for (int r = 0; r < 4; r++) begin
                for (int c = 0; c < 4; c++) begin
                    shadow_c[t][r][c] = 32'sd0;
                end
            end
        end
    endfunction

    // Unpack little-endian row-major 128-bit vector into 4x4 signed INT8 array
    function void unpack_tile(input logic [127:0] vec, output logic signed [7:0] mat [4][4]);
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) begin
                mat[r][c] = vec[((r * 4 + c) * 8) +: 8];
            end
        end
    endfunction

    // 1. Track a_cache / b_cache writes continuously
    task track_writes();
        forever begin
            @(vif.mon_cb);
            if (vif.mon_cb.wr_en) begin
                if (vif.mon_cb.wr_target == TARGET_A)
                    shadow_a[vif.mon_cb.wr_addr] = vif.mon_cb.wr_data;
                else
                    shadow_b[vif.mon_cb.wr_addr] = vif.mon_cb.wr_data;
            end
        end
    endtask

    // 2. Passively track host c_cache readouts continuously (1-cycle BRAM latency)
    task track_c_reads();
        bit         pending_rd   = 1'b0;
        logic [8:0] pending_addr = '0;
        forever begin
            @(vif.mon_cb);
            if (pending_rd) begin
                shadow_c[pending_addr[8:4]][pending_addr[3:2]][pending_addr[1:0]] = vif.mon_cb.host_c_rd_data;
            end
            if (!vif.mon_cb.rst && vif.mon_cb.host_c_rd_en) begin
                pending_rd   = 1'b1;
                pending_addr = vif.mon_cb.host_c_rd_addr;
            end else begin
                pending_rd   = 1'b0;
            end
        end
    endtask

    // 3. Capture start_tile transactions without blocking on host_c_rd_en bursts
    task track_tiles();
        compute_txn tr;
        logic [8:0] a_addr, b_addr;

        forever begin
            @(vif.mon_cb);

            if (!vif.mon_cb.rst && vif.mon_cb.start_tile) begin
                tr             = new("MON");
                tr.rd_bank     = vif.mon_cb.rd_bank;
                tr.a_tile_id   = vif.mon_cb.a_tile_id;
                tr.b_tile_id   = vif.mon_cb.b_tile_id;
                tr.c_tile_id   = vif.mon_cb.c_tile_id;
                tr.clear_accum = vif.mon_cb.clear_accum;
                tr.is_last_k   = vif.mon_cb.is_last_k;
                tr.relu_enable = vif.mon_cb.relu_enable;
                tr.valid_m     = vif.mon_cb.valid_m;
                tr.valid_n     = vif.mon_cb.valid_n;
                tr.valid_k     = vif.mon_cb.valid_k;

                a_addr      = {tr.rd_bank, tr.a_tile_id};
                b_addr      = {tr.rd_bank, tr.b_tile_id};
                tr.A_packed = shadow_a[a_addr];
                tr.B_packed = shadow_b[b_addr];
                unpack_tile(tr.A_packed, tr.A);
                unpack_tile(tr.B_packed, tr.B);

                // Wait for ST_DONE from output_manager
                do begin
                    @(vif.mon_cb);
                end while (!vif.mon_cb.ST_DONE);

                // Fork a lightweight check for final K-chunks so track_tiles never misses the next start_tile
                if (tr.is_last_k) begin
                    compute_txn tr_copy = tr.copy();
                    fork
                        begin
                            // Wait for 2-cycle driver gap + 16-beat host readout + 1-cycle BRAM latency
                            repeat (25) @(vif.mon_cb);
                            tr_copy.actual_c = shadow_c[tr_copy.c_tile_id];
                            mon2scb.put(tr_copy);
                        end
                    join_none
                end else begin
                    mon2scb.put(tr.copy());
                end
            end
        end
    endtask

    task run();
        fork
            track_writes();
            track_c_reads();
            track_tiles();
        join
    endtask

endclass : monitor

`endif // MONITOR_SV