`timescale 1ns / 1ps
`default_nettype none
import accelerator_pkg::*;

module axis_input_adapter (
//system
    input  logic clk,
    input  logic rst,
//S_AXIS_SLAVE
    input  logic [AXIS_W-1:0] s_axis_tdata,
    input  logic s_axis_tvalid,
    output logic s_axis_tready,
    input  logic s_axis_tlast,
//FSM_CONTROL
    input  logic load_en,
    input  buf_target_e load_target,
    input  logic wr_bank,
    input  logic [7:0] base_tile_id,
    input  logic [8:0] num_tiles,
//BRAM Write
    output logic wr_en,
    output buf_target_e wr_target,
    output logic [8:0] wr_addr,
    output logic [TILE_M*TILE_K*DATA_W-1:0] wr_data,
//status
    output logic load_done,
    output err_code_e err_code
);
//internal_wires
logic [95:0] word_buf;
logic [1:0]  beat_cnt;
logic [7:0]  tile_cnt;
logic hs, is_last_beat_of_tile, is_final_beat;

always_comb begin
    s_axis_tready        = load_en && (err_code == ERR_NONE) && (num_tiles != 9'd0);
    hs                   = s_axis_tvalid && s_axis_tready;
    is_last_beat_of_tile = (beat_cnt == 2'd3);
    is_final_beat        = is_last_beat_of_tile && (9'(tile_cnt) == (num_tiles - 9'd1));
    wr_en                = hs && is_last_beat_of_tile;
    wr_target            = load_target;
    wr_addr              = {wr_bank, (base_tile_id + tile_cnt)};
    wr_data              = {s_axis_tdata, word_buf};
    load_done            = hs && is_final_beat && s_axis_tlast;
end

always_ff @(posedge clk) begin
    if (rst || !load_en) begin
        beat_cnt <= '0;
        tile_cnt <= '0;
        word_buf <= '0;
        err_code <= ERR_NONE;
    end else if (hs) begin
        // TLAST protocol error checking
        if (s_axis_tlast && !is_final_beat) begin
            err_code <= ERR_TLAST_EARLY;
        end else if (!s_axis_tlast && is_final_beat) begin
            err_code <= ERR_TLAST_LATE;
        end

        // Beat packing & counter updates
        if (!is_last_beat_of_tile) begin
            word_buf[beat_cnt * 32 +: 32] <= s_axis_tdata;
            beat_cnt <= beat_cnt + 2'd1;
        end else begin
            beat_cnt <= 2'd0;
            if (!is_final_beat) begin
                tile_cnt <= tile_cnt + 8'd1;
            end
        end
    end
end

endmodule : axis_input_adapter
`default_nettype wire