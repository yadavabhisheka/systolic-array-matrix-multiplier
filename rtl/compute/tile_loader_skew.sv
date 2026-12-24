import accelerator_pkg::*;
module tile_loader_skew(
//clk and rst
input logic clk,
input logic rst,
//tile control signals
input logic start_tile,
input logic rd_bank,
input logic [7:0]a_tile_id,
input logic [7:0]b_tile_id,
input dim_t valid_m,
input dim_t valid_n,
input dim_t valid_k,
//status signals
output logic loader_busy,
output logic wave_done,
//BRAM
output logic a_rd_en,
output logic [8:0]a_rd_addr,
input logic [TILE_M*TILE_N*DATA_W-1:0]a_rd_data,

output logic b_rd_en,
output logic [8:0]b_rd_addr,
input logic [TILE_M*TILE_N*DATA_W-1:0]b_rd_data,
//Array Control Signals
output logic weight_load,
output logic mac_enable,
output logic [TILE_M*TILE_N*DATA_W-1:0]b_padded_flat,
output logic [TILE_M*DATA_W-1:0]act_skew_flat,
output logic [TILE_M-1:0]act_valid_out

);
typedef enum logic[1:0] {ST_IDLE, ST_PRELOAD, ST_WAVE } loader_state_e;//fsm loadder states
loader_state_e state;
logic [127:0]a_tile_reg;//register to hold the current A tile data for skewing
logic [3:0]wave_step;//counter to track the current wave step in the systolic array

always_ff @(posedge clk) begin
    //if rst is asserted, reset the state machine and registers
    if (rst) begin
        state      <= ST_IDLE;
        a_tile_reg <= '0;
        wave_step  <= 4'd0;
    end else begin
        case (state)
            ST_IDLE: begin
                if (start_tile) begin//when start_tile is asserted, transition to the preload state and load the A tile data into the register
                    state <= ST_PRELOAD;//transition to preload state
                end
            end

            ST_PRELOAD: begin
                a_tile_reg <= a_rd_data;//load the A tile data into the register
                wave_step  <= 4'd0;//reset the wave step
                state      <= ST_WAVE;//transition to the wave state
            end

            ST_WAVE: begin
                if (wave_step == 4'd10) begin//when the wave step reaches 10, transition back to the idle state and reset the wave step
                    wave_step <= 4'd0;
                    state     <= ST_IDLE;
                end else begin
                    wave_step <= wave_step + 4'd1;//increment the wave step for the next cycle
                end
            end

            default: begin
                state <= ST_IDLE;
            end
        endcase
    end
end

always_comb begin 
    a_rd_en = (state == ST_IDLE) && start_tile;//enable read from A BRAM when in idle state and start_tile is asserted
    b_rd_en = (state == ST_IDLE) && start_tile;//enable read from B BRAM when in idle state and start_tile is asserted
    a_rd_addr = {rd_bank, a_tile_id};//set the read address for A BRAM based on the bank and tile ID
    b_rd_addr = {rd_bank, b_tile_id};//set the read address for B BRAM based on the bank and tile ID
    weight_load = (state == ST_PRELOAD);//assert weight_load when in preload state to load weights into the systolic array
    mac_enable = (state == ST_WAVE);//assert mac_enable when in wave state to enable MAC operations in the systolic array
    loader_busy = (state != ST_IDLE);//assert loader_busy when not in idle state to indicate that the loader is busy
    wave_done = (state == ST_WAVE) && (wave_step == 4'd10);//assert wave_done when in wave state and wave_step reaches 10 to indicate that the wave operation is complete

    for(int k=0;k < 4;k=k+1)begin//iterate over the 4x4 B tile to copy valid data into the padded output
    for(int c=0;c<4;c=c+1)begin
        if((k < valid_k)&&(c<valid_n))begin//copy valid B tile data into the padded output
           b_padded_flat[((k*4+c)*8)+:8]=b_rd_data[((k*4+c)*8)+:8];//copy valid B tile data into the padded output
        end else begin
           b_padded_flat[((k*4+c)*8)+:8] = 8'sd0;//pad with zeros if the current index exceeds the valid dimensions of the B tile
        end
    end
end

    
end

always_comb begin
    act_skew_flat = '0;
    act_valid_out = '0;
    if (state == ST_WAVE) begin
        for (int r = 0; r < TILE_M; r = r + 1) begin
            if ((int'(wave_step) >= r) && (int'(wave_step) < (r + TILE_M))) begin
                act_valid_out[r] = 1'b1; // Always propagate valid beat so c_valid_out[3] always completes
                if ((dim_t'(int'(wave_step) - r) < valid_m) && (dim_t'(r) < valid_k)) begin
                    act_skew_flat[(r * DATA_W) +: DATA_W] =
                        a_tile_reg[(((int'(wave_step) - r) * TILE_K + r) * DATA_W) +: DATA_W];
                end else begin
                    act_skew_flat[(r * DATA_W) +: DATA_W] = 8'sd0; // Zero-pad out-of-bounds data
                end
            end
        end
    end
end


endmodule:tile_loader_skew