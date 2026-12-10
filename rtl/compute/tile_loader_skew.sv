import accelerator_pkg::*;
module tile_loader_skew(
input logic clk,
input logic rst,

input logic start_tile,
input logic rd_bank,
input logic [7:0]a_tile_id,
input logic [7:0]b_tile_id,
input dim_t valid_m,
input dim_t valid_n,
input dim_t valid_k,

output logic loader_busy,
output logic wave_done,

output logic a_rd_en,
output logic [8:0]a_rd_addr,
input logic [TILE_M*TILE_N*DATA_W-1:0]a_rd_data,

output logic b_rd_en,
output logic [8:0]b_rd_addr,
input logic [TILE_M*TILE_N*DATA_W-1:0]b_rd_data,

output logic weight_load,
output logic mac_enable,
output logic [TILE_M*TILE_N*DATA_W-1:0]b_padded_flat,
output logic [TILE_M*DATA_W-1:0]act_skew_flat,
output logic [TILE_M-1:0]act_valid_out

);
typedef enum logic[1:0] {ST_IDLE, ST_PRELOAD, ST_WAVE } loader_state_e;
loader_state_e state;
logic [127:0]a_tile_reg;
logic [3:0]wave_step;

always_ff @(posedge clk) begin
    if (rst) begin
        state      <= ST_IDLE;
        a_tile_reg <= '0;
        wave_step  <= 4'd0;
    end else begin
        case (state)
            ST_IDLE: begin
                if (start_tile) begin
                    state <= ST_PRELOAD;
                end
            end

            ST_PRELOAD: begin
                a_tile_reg <= a_rd_data;
                wave_step  <= 4'd0;
                state      <= ST_WAVE;
            end

            ST_WAVE: begin
                if (wave_step == 4'd10) begin
                    wave_step <= 4'd0;
                    state     <= ST_IDLE;
                end else begin
                    wave_step <= wave_step + 4'd1;
                end
            end

            default: begin
                state <= ST_IDLE;
            end
        endcase
    end
end

always_comb begin 

    a_rd_en = (state == ST_IDLE) && start_tile;

    b_rd_en = (state == ST_IDLE) && start_tile;

    a_rd_addr = {rd_bank, a_tile_id};

    b_rd_addr = {rd_bank, b_tile_id};

    weight_load = (state == ST_PRELOAD);

    mac_enable = (state == ST_WAVE);

    loader_busy = (state != ST_IDLE);

    wave_done = (state == ST_WAVE) && (wave_step == 4'd10);

    for(int k=0;k < 4;k=k+1)begin
    for(int c=0;c<4;c=c+1)begin
        if((k < valid_k)&&(c<valid_n))begin
           b_padded_flat[((k*4+c)*8)+:8]=b_rd_data[((k*4+c)*8)+:8];
        end else begin
           b_padded_flat[((k*4+c)*8)+:8] = 8'sd0;
        end
    end
end

    
end


always_comb begin

        act_skew_flat = '0;
        act_valid_out = '0;
    if(state==ST_WAVE)begin
    for(int r = 0; r < TILE_M; r=r+1)begin
        if ((int'(wave_step) >= r) &&
                    (int'(wave_step) < (r + TILE_K)) &&
                    (dim_t'(r) < valid_m) &&
                    (dim_t'(int'(wave_step) - r) < valid_k)) begin
                    act_skew_flat[(r * DATA_W) +: DATA_W] =
                        a_tile_reg[((r * TILE_K + (int'(wave_step) - r)) * DATA_W) +: DATA_W];
                    act_valid_out[r] = 1'b1;
            end 
        end
    end
    end


endmodule:tile_loader_skew