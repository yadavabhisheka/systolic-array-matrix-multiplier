import accelerator_pkg::*;
module compute_storage_top(
    input logic clk,
    input logic rst,

    input logic wr_en,
    input buf_target_e wr_target,
    input logic [8:0]wr_addr,
    input logic [TILE_M*TILE_K*DATA_W-1:0]wr_data,


    input logic start_tile,
    input logic rd_bank,
    input logic [7:0] a_tile_id,
    input logic [7:0] b_tile_id,
    input logic [4:0] c_tile_id,

    input logic clear_accum,
    input logic is_last_k,
    input logic relu_enable,

    input dim_t valid_m,
    input dim_t valid_n,
    input dim_t valid_k,

    output logic busy,
    output logic ST_DONE,

    input logic host_c_rd_en,
    input logic[8:0]host_c_rd_addr,
    output acc_t host_c_rd_data
);

logic a_rd_en;
logic [8:0]a_rd_addr;
logic [127:0]a_rd_data;
logic b_rd_en;
logic [8:0]b_rd_addr;
logic [127:0]b_rd_data;

logic weight_load;
logic mac_enable;
logic [127:0]b_padded_flat;
logic [31:0]act_skew_flat;
logic [3:0] act_valid_out;

logic [127:0]c_out_flat;
logic [3:0]c_valid_out;

logic om_c_rd_en;
logic [8:0]om_c_rd_addr;
acc_t c_rd_data;
logic c_wr_en;
logic [8:0]c_wr_addr;
acc_t c_wr_data;

logic loader_busy;
logic wave_done;
logic accum_busy;
logic accum_done;

logic c_rd_en_mux;
logic [8:0] c_rd_addr_mux;

assign busy = loader_busy || accum_busy;
assign ST_DONE = accum_done;

assign c_rd_en_mux = accum_busy ? om_c_rd_en : host_c_rd_en;
assign c_rd_addr_mux = accum_busy ? om_c_rd_addr : host_c_rd_addr;
assign host_c_rd_data = c_rd_data;

tile_storage u_tile_storage (
        .clk       (clk),
        .wr_en     (wr_en),
        .wr_target (wr_target),
        .wr_addr   (wr_addr),
        .wr_data   (wr_data),

        .a_rd_en   (a_rd_en),
        .a_rd_addr (a_rd_addr),
        .a_rd_data (a_rd_data),

        .b_rd_en   (b_rd_en),
        .b_rd_addr (b_rd_addr),
        .b_rd_data (b_rd_data),

        .c_wr_en   (c_wr_en),
        .c_wr_addr (c_wr_addr),
        .c_wr_data (c_wr_data),

        .c_rd_en   (c_rd_en_mux),
        .c_rd_addr (c_rd_addr_mux),
        .c_rd_data (c_rd_data)
    );

    tile_loader_skew u_tile_loader_skew (
        .clk           (clk),
        .rst           (rst),

        .start_tile    (start_tile),
        .rd_bank       (rd_bank),
        .a_tile_id     (a_tile_id),
        .b_tile_id     (b_tile_id),
        .valid_m       (valid_m),
        .valid_n       (valid_n),
        .valid_k       (valid_k),

        .loader_busy   (loader_busy),
        .wave_done     (wave_done),

        .a_rd_en       (a_rd_en),
        .a_rd_addr     (a_rd_addr),
        .a_rd_data     (a_rd_data),

        .b_rd_en       (b_rd_en),
        .b_rd_addr     (b_rd_addr),
        .b_rd_data     (b_rd_data),

        .weight_load   (weight_load),
        .mac_enable    (mac_enable),
        .b_padded_flat (b_padded_flat),
        .act_skew_flat (act_skew_flat),
        .act_valid_out (act_valid_out)
    );

    systolic_array u_systolic_array (
        .clk            (clk),
        .rst            (rst),
        .acc_clear      (1'b0),
        .weight_load    (weight_load),
        .mac_enable     (mac_enable),
        .act_in_flat    (act_skew_flat),
        .valid_in       (act_valid_out),
        .psum_seed_flat ('0),
        .weight_flat    (b_padded_flat),
        .c_out_flat     (c_out_flat),
        .c_valid_out    (c_valid_out)
    );

    output_manager u_output_manager (
        .clk         (clk),
        .rst         (rst),

        .tile_start  (start_tile),
        .c_tile_id   (c_tile_id),
        .clear_accum (clear_accum),
        .is_last_k   (is_last_k),
        .relu_enable (relu_enable),
        .valid_m     (valid_m),
        .valid_n     (valid_n),
        .accum_busy  (accum_busy),
        .accum_done  (accum_done),

        .c_out_flat  (c_out_flat),
        .c_valid_out (c_valid_out),

        .c_rd_en     (om_c_rd_en),
        .c_rd_addr   (om_c_rd_addr),
        .c_rd_data   (c_rd_data),
        .c_wr_en     (c_wr_en),
        .c_wr_addr   (c_wr_addr),
        .c_wr_data   (c_wr_data)
    );


endmodule:compute_storage_top