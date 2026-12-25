import  accelerator_pkg::*;
module relu_unit(//Rectified Linear Unit (ReLU) Activation Function
    input acc_t data_in,
    input logic relu_enable,
    input logic is_last_k,
    output acc_t data_out
);
always_comb begin
if(relu_enable&&is_last_k&&data_in[ACC_W-1])begin//and logic for ReLU activation function
    data_out = '0;//if ReLU is enabled and the input data is negative, output zero
end else data_out = data_in;//pass-through if ReLU is disabled or not the last K iteration
end

endmodule:relu_unit