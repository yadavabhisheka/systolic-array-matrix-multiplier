import accelerator_pkg::*;

module tb_tile_loader;

    // CLOCK
    logic clk;

    // INTERFACE
    tile_loader_if tl_if(clk);

    // TEST HANDLE
    tile_loader_test test;


    // DUT INSTANTIATION
    tile_loader_skew dut (

        .clk             (clk),
        .rst             (tl_if.rst),

        .start_tile      (tl_if.start_tile),

        .rd_bank         (tl_if.rd_bank),
        .a_tile_id       (tl_if.a_tile_id),
        .b_tile_id       (tl_if.b_tile_id),

        .valid_m         (tl_if.valid_m),
        .valid_n         (tl_if.valid_n),
        .valid_k         (tl_if.valid_k),

        .loader_busy     (tl_if.loader_busy),
        .wave_done       (tl_if.wave_done),

        .a_rd_en         (tl_if.a_rd_en),
        .a_rd_addr       (tl_if.a_rd_addr),
        .a_rd_data       (tl_if.a_rd_data),

        .b_rd_en         (tl_if.b_rd_en),
        .b_rd_addr       (tl_if.b_rd_addr),
        .b_rd_data       (tl_if.b_rd_data),

        .weight_load     (tl_if.weight_load),
        .mac_enable      (tl_if.mac_enable),

        .b_padded_flat   (tl_if.b_padded_flat),
        .act_skew_flat   (tl_if.act_skew_flat),
        .act_valid_out   (tl_if.act_valid_out)

    );


    // CLOCK GENERATION
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end


    // TEST INITIALIZATION
    initial begin

        tl_if.rst        = 1'b1;
        tl_if.start_tile = 1'b0;

        tl_if.rd_bank    = 1'b0;
        tl_if.a_tile_id  = '0;
        tl_if.b_tile_id  = '0;

        tl_if.valid_m    = '0;
        tl_if.valid_n    = '0;
        tl_if.valid_k    = '0;

        tl_if.a_rd_data  = '0;
        tl_if.b_rd_data  = '0;

        test = new(tl_if, tl_if);

        test.run();

        $display("________________________________________________");
        $display("             SIMULATION FINISHED                ");
        $display("________________________________________________");

        $finish;

    end

endmodule : tb_tile_loader