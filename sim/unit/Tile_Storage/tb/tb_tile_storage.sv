
module tb_tile_storage;

    import accelerator_pkg::*;

    // Clock
    logic clk;

    // Interface
    tile_storage_if ts_if(clk);

    // DUT
    tile_storage dut (
        .clk        (clk),

        .wr_en      (ts_if.wr_en),
        .wr_target  (ts_if.wr_target),
        .wr_addr    (ts_if.wr_addr),
        .wr_data    (ts_if.wr_data),

        .a_rd_en    (ts_if.a_rd_en),
        .a_rd_addr  (ts_if.a_rd_addr),
        .a_rd_data  (ts_if.a_rd_data),

        .b_rd_en    (ts_if.b_rd_en),
        .b_rd_addr  (ts_if.b_rd_addr),
        .b_rd_data  (ts_if.b_rd_data),

        .c_wr_en    (ts_if.c_wr_en),
        .c_wr_addr  (ts_if.c_wr_addr),
        .c_wr_data  (ts_if.c_wr_data),

        .c_rd_en    (ts_if.c_rd_en),
        .c_rd_addr  (ts_if.c_rd_addr),
        .c_rd_data  (ts_if.c_rd_data)
    );

    // Test Handle
    tile_storage_test test;

    // Clock Generation
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Test Execution
    initial begin

        // Create Test Object
        test = new(ts_if, ts_if);

        // Run Test
        test.run();

        $display("[TB] Simulation finished");

        $finish;

    end

endmodule : tb_tile_storage
