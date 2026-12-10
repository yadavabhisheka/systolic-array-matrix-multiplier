import  accelerator_pkg::*;
module relu_unit(
    input acc_t data_in,
    input logic relu_enable,
    input logic is_last_k,
    output acc_t data_out
);
always_comb begin
if(relu_enable&&is_last_k&&data_in[ACC_W-1])begin
    data_out = '0;
end else data_out = data_in;
end

endmodule:relu_unit