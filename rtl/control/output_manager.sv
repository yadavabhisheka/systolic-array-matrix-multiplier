import accelerator_pkg::*;
module output_manager(
    input logic clk,
    input logic rst,

    input logic tile_start,
    input logic [4:0]c_tile_id,
    input logic clear_accum,
    input logic is_last_k,
    input logic relu_enable,
    input dim_t valid_m,
    input dim_t valid_n,
    output logic accum_busy,
    output logic accum_done,
    
    input logic [TILE_N*ACC_W-1:0] c_out_flat,
    input logic [TILE_N-1:0] c_valid_out,

    output logic c_rd_en,
    output logic [8:0]c_rd_addr,
    input acc_t c_rd_data,
    output logic c_wr_en,
    output logic [8:0]c_wr_addr,
    output acc_t c_wr_data

);

typedef enum logic[1:0] {OM_IDLE, OM_CAPTURE, OM_READ, OM_WRITE} om_state_e;

om_state_e state;
acc_t tile_sum[0:TILE_M-1][0:TILE_N-1];
logic [2:0]row_cnt [0:TILE_N-1];
logic [3:0]elem_idx;

logic [1:0]cur_r,cur_c;
acc_t raw_sum;
acc_t relu_out;

assign cur_r = elem_idx[3:2];
assign cur_c = elem_idx[1:0];
assign raw_sum = clear_accum ? tile_sum[cur_r][cur_c]:($signed(c_rd_data)+$signed(tile_sum[cur_r][cur_c]));

relu_unit u_relu(
    .data_in(raw_sum),
    .relu_enable(relu_enable),
    .is_last_k(is_last_k),
    .data_out(relu_out)
);

always_ff @( posedge clk ) begin 
    if(rst)begin
        state<=OM_IDLE;
        elem_idx <= 4'd0;
        for(int c=0;c<TILE_N;c=c+1)begin
            row_cnt[c]<=3'd0;
            for(int r=0;r<TILE_M;r=r+1)begin
                tile_sum[r][c]<='0;
            end
        end
    end else begin
        case(state)
        OM_IDLE: begin
            if(tile_start)begin
                elem_idx <= 4'd0;
                for(int c = 0;c<TILE_N;c=c+1)begin
                    row_cnt[c]<=3'd0;
                    for(int r=0;r<TILE_M;r=r+1)begin
                        tile_sum[r][c]<='0;
                    end
                end
            state<=OM_CAPTURE;
            end
        end
        OM_CAPTURE:begin
            for(int c=0; c<TILE_N; c=c+1)begin
                if(c_valid_out[c]&&(row_cnt[c]<3'd4))begin
                    tile_sum[row_cnt[c][1:0]][c]<=$signed(c_out_flat[(c*ACC_W)+:ACC_W]);
                    row_cnt[c] <=row_cnt[c] +3'd1;
                end
            end
        
        if (c_valid_out[TILE_N-1] && (row_cnt[TILE_N-1] == (valid_m - 3'd1))) begin
                        elem_idx <= 4'd0;
                        state    <= clear_accum ? OM_WRITE : OM_READ;
                    end
        end
        OM_READ:begin
            state<=OM_WRITE;
        end
        OM_WRITE: begin
                    if (elem_idx == 4'd15) begin
                        elem_idx <= 4'd0;
                        state    <= OM_IDLE;
                    end else begin
                        elem_idx <= elem_idx + 4'd1;
                        state    <= clear_accum ? OM_WRITE : OM_READ;
                    end
                end

                default: begin
                    state <= OM_IDLE;
                end
        endcase
 end
end
    always_comb begin
        c_rd_en    = (state == OM_READ);
        c_rd_addr  = {c_tile_id, cur_r, cur_c};

        c_wr_en    = (state == OM_WRITE);
        c_wr_addr  = {c_tile_id, cur_r, cur_c};
        c_wr_data  = ((dim_t'(cur_r) < valid_m) && (dim_t'(cur_c) < valid_n)) ? relu_out : '0;

        accum_busy = (state != OM_IDLE);
        accum_done = (state == OM_WRITE) && (elem_idx == 4'd15);
    end



endmodule: output_manager