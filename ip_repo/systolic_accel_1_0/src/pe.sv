//Processing Element v1: Optimizied Zero Dectection MAC
//Single Cycle operation everything happens on one clk cycle
`timescale 1ns / 1ps
import accelerator_pkg::*;
module pe(
//control_signals
input logic clk,
input logic rst,
input logic acc_clear,
input logic weight_load,
input logic mac_enable,
input logic valid_in,

//input_values
input data_t weight_in,
input data_t activation_in,
input acc_t acc_in,

//output_to_next_pe
output data_t activation_out,
(* use_dsp = "yes" *)
output acc_t acc_out,
//valid_output_is_propagating
output logic valid_out
);
//weight_reg
data_t weight_reg;
logic weight_valid;
//datapath_logics
logic zero_detect;
logic mac_active;
data_t mul_a;
data_t mul_w;
(* use_dsp = "yes" *)
prod_t product;
acc_t product_ext;
(* use_dsp = "yes" *)
acc_t acc_next;
always_comb begin : mux_mac
    //zero_detection_if_0_no_need_to_multiply
    zero_detect = (activation_in=='0) || (weight_reg=='0);
    //whether_each_signal_is_ready
    mac_active = mac_enable && valid_in && weight_valid && !zero_detect && !weight_load;
    //values_to_multiply
    mul_a = mac_active ? activation_in : '0;
    mul_w = mac_active ? weight_reg : '0;
    //product_of_weight_activation
    product = mul_a * mul_w;
    //sign_extension_using_concatation
    product_ext = acc_t'(product);
    //final_multiply_and_accumulate
    acc_next = mac_active ? (acc_in + product_ext) : acc_in;

end

//sync_clk: target 100MHZ
always_ff @( posedge clk ) begin : priority_statements
//Priority 1: if rst=1'b1 everything goes to zero
if(rst)begin
    weight_reg <= '0;
    weight_valid <= 1'b0;
    acc_out <= '0;
    activation_out <= '0;
    valid_out <= 1'b0;
    //Priority 2: if acc_clear=1'b1 outputs goes to zero
end else if(acc_clear) begin
    acc_out <= '0;
    activation_out <= '0;
    valid_out <= 1'b0;
    //Priority 3: if rst and acc_clear is down lets load the weights
end else if(weight_load)begin 
    weight_reg <= weight_in;
    weight_valid <= 1'b1;
    acc_out <= acc_in;
    activation_out <= '0;
    valid_out <= 1'b0;
    //Last priority: just assign the outputs
end else begin 
    acc_out <= acc_next;
    activation_out <= activation_in;
    valid_out <= valid_in;
end
end

endmodule : pe