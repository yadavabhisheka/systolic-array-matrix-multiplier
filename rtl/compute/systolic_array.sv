import accelerator_pkg::*;
module systolic_array(
//ctrl_inputs
input logic clk,
input logic rst,
input logic acc_clear,
input logic weight_load,
input logic mac_enable,

//data_&_valid_i/p
input logic [TILE_M*DATA_W-1:0] act_in_flat,
input logic [TILE_M-1:0] valid_in,
input logic [TILE_N*ACC_W-1:0] psum_seed_flat,
input logic [TILE_M*TILE_N*DATA_W-1:0] weight_flat,

//outputs
output logic [TILE_N*ACC_W-1:0] c_out_flat,
output logic [TILE_N-1:0] c_valid_out
);
data_t act_pipe [0:TILE_M-1][0:TILE_N-1];
acc_t acc_pipe [0:TILE_M-1][0:TILE_N-1];
logic valid_pipe [0:TILE_M-1][0:TILE_N-1];

genvar r,c;
generate
    for(r=0;r<TILE_M;r=r+1)begin :row
        for(c=0;c<TILE_N;c=c+1)begin:col
            pe u_pe(.clk(clk),.rst(rst),.acc_clear(acc_clear),.weight_load(weight_load),
                .mac_enable(mac_enable),.weight_in(data_t'(weight_flat[((r*TILE_N+c)*DATA_W) +: DATA_W])),
                .activation_in((c == 0) ? data_t'(act_in_flat[r * DATA_W +: DATA_W]) : act_pipe[r][c-1])
                ,.valid_in((c == 0) ? valid_in[r] : valid_pipe[r][c-1])
                ,.acc_in((r == 0) ? acc_t'(psum_seed_flat[c * ACC_W +: ACC_W]) : acc_pipe[r-1][c])
                ,.activation_out(act_pipe[r][c]),.acc_out(acc_pipe[r][c]),.valid_out(valid_pipe[r][c]));


        end
    end
endgenerate
genvar out_c;
generate
        for(out_c=0;out_c<TILE_N;out_c=out_c+1)begin
                assign c_out_flat[out_c*ACC_W+:ACC_W] = acc_pipe[TILE_M-1][out_c];
                assign c_valid_out[out_c] = valid_pipe[TILE_M-1][out_c];
        end
endgenerate

endmodule:systolic_array