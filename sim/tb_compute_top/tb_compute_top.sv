`timescale 1ns/1ps

module tb_compute_top;
    import accelerator_pkg::*;

    // Include OOP testbench files in dependency order
    `include "compute_txn.sv"
    `include "generator.sv"
    `include "driver.sv"
    `include "monitor.sv"
    `include "scoreboard.sv"
    `include "env.sv"
    `include "test.sv"

    // 100 MHz System Clock (10 ns period)
    logic clk;
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Virtual Interface Instance
    compute_if vif (.clk(clk));

    // DUT Instance
    compute_storage_top dut (
        .clk            (clk),
        .rst            (vif.rst),

        .wr_en          (vif.wr_en),
        .wr_target      (vif.wr_target),
        .wr_addr        (vif.wr_addr),
        .wr_data        (vif.wr_data),

        .start_tile     (vif.start_tile),
        .rd_bank        (vif.rd_bank),
        .a_tile_id      (vif.a_tile_id),
        .b_tile_id      (vif.b_tile_id),
        .c_tile_id      (vif.c_tile_id),

        .clear_accum    (vif.clear_accum),
        .is_last_k      (vif.is_last_k),
        .relu_enable    (vif.relu_enable),

        .valid_m        (vif.valid_m),
        .valid_n        (vif.valid_n),
        .valid_k        (vif.valid_k),

        .busy           (vif.busy),
        .ST_DONE        (vif.ST_DONE),

        .host_c_rd_en   (vif.host_c_rd_en),
        .host_c_rd_addr (vif.host_c_rd_addr),
        .host_c_rd_data (vif.host_c_rd_data)
    );

    // Run Test
    test t;
    initial begin
        t = new(vif, 20);
        t.run();
        $finish;
    end

endmodule : tb_compute_top