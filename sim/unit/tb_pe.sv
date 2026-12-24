`timescale 1ns/1ps

module tb_pe;
import accelerator_pkg::*;
//DUT Signals
logic clk= 0;
logic rst = 1;
logic acc_clear = 0;
logic weight_load = 0;
logic mac_enable = 0;
logic valid_in = 0;
logic signed [7:0] weight_in = 0;
logic signed [7:0] activation_in = 0;
logic signed [31:0] acc_in = 0;
logic signed [7:0] activation_out;
logic signed [31:0] acc_out;
logic valid_out;
//reference variables & counters
logic signed [7:0] ref_weight = 0; //check whether DUT stored correct weight
logic ref_valid = 0;
int passed = 0;
int failed = 0;
//instantiate
pe dut (.*);
always #5 clk = ~clk;

task automatic step(input string name,
    input logic r,c,l,en,v,
    input logic signed [7:0] w,a,
    input logic signed [31:0] s);
//expected result var
    logic signed [31:0] exp_sum;
    logic signed [7:0] exp_act;
    logic signed [7:0] exp_ma, exp_mw;
    logic exp_valid;    
    logic exp_zero;
    logic exp_mac;
    logic iso_ok;
    longint signed wide_sum;
//Drive inputs at -ve clk edge
    @(negedge clk);
    rst = r;
    acc_clear = c;
    weight_load = l;
    mac_enable = en;
    valid_in = v;
    weight_in = w;
    activation_in = a;
    acc_in = s;
//zero detection & operand isolation
    exp_zero = (a == 0 || ref_weight == 0);
    exp_mac = en && v && ref_valid && !exp_zero && !l;
    exp_ma = exp_mac ? a : 8'sd0;
    exp_mw = exp_mac ? ref_weight : 8'sd0;
    #1;
    iso_ok = (dut.zero_detect === exp_zero) &&
             (dut.mac_active === exp_mac) &&
             (dut.mul_a === exp_ma) && (dut.mul_w === exp_mw);    
//golden ref model
    if (r) begin
        ref_weight = 0; ref_valid = 0;
        exp_sum = 0; exp_act = 0; exp_valid = 0;
    end else if (c) begin
        exp_sum = 0; exp_act = 0; exp_valid = 0;
    end else if (l) begin
        ref_weight = w; ref_valid = 1;
        exp_sum = s; exp_act = 0; exp_valid = 0;
    end else begin
        wide_sum = longint'(s);//calculate result before truncate it to 32 bits
        if (en && v && ref_valid)
        wide_sum = longint'(s) + longint'(a) * longint'(ref_weight);
        exp_sum = wide_sum [31:0]; // intentional INT32 wraparound
        exp_act = a; exp_valid = v;    
    end
    @(posedge clk); #1;
    if (iso_ok && acc_out === exp_sum &&
        activation_out === exp_act && valid_out === exp_valid &&
        dut.weight_reg === ref_weight && dut.weight_valid === ref_valid) begin
        passed++;
        $display("PASS %s | expected= %0d actual = %0d",
        name, exp_sum, acc_out);
    end else begin
        failed++;
        $error("FAIL %s | ACC exp=%0d got=%0d ACT exp=%0d got=%0d VALID exp=%b got=%b W exp=%0d got=%0d WV exp=%b got=%b isolation_ok=%b",
        name,exp_sum,acc_out,exp_act,activation_out,exp_valid,valid_out,ref_weight,dut.weight_reg,ref_valid,dut.weight_valid,iso_ok);
    end    
endtask
    task automatic load (input string name, input logic signed [7:0] w);
    step(name,0,0,1,0,0,w,0,0);
endtask
    task automatic mac (input string name, input logic signed [7:0] a,
    input logic signed [31:0] s, input logic en = 1, v = 1);
    step(name,0,0,0,en,v,0,a,s);
endtask

initial begin
        // Establish a known state before checking combinational signals.
        @(posedge clk); #1;
        step("TC01_RESET",1,0,0,1,1,5,4,10);
        mac("TC02_UNLOADED",7,10);
        step("TC03_LOAD",0,0,1,1,1,6,9,15);
        mac("TC04_POS_POS",4,10);
        mac("TC05_NEG_POS",-5,40);
        load("TC06_LOAD",-7);
        mac("TC06_POS_NEG",3,5);
        mac("TC07_NEG_NEG",-4,-10);
        mac("TC08_ZERO_ACT",0,55);
        load("TC09_LOAD_ZERO",0);
        mac("TC09_ZERO_WEIGHT",12,-20);
        load("TC10_LOAD",5);
        mac("TC10_INVALID",9,33,1,0);
        mac("TC11_DISABLED",9,33,0,1);
        step("TC12_CLEAR",0,1,0,1,1,0,9,33);
        mac("TC12_RETAIN",2,0);
        step("TC13_CLEAR_OVER_LOAD",0,1,1,1,1,99,9,33);
        mac("TC13_REUSE_1",2,0);
        mac("TC13_REUSE_2",3,10);
        step("TC13_RESET_PRIORITY",1,1,1,1,1,99,9,33);
        mac("TC13_UNLOADED",2,10);
        load("TC14_LOAD_1",3);
        mac("TC14_WEIGHT_1",2,0);
        load("TC14_LOAD_2",-4);
        mac("TC14_WEIGHT_2",2,0);
        load("TC15_LOAD_MIN",8'sh80);
        mac("TC15_MAX_POS",8'sh80,0);
        mac("TC16_MAX_NEG",127,0);
        load("TC17_LOAD",1);
        mac("TC17_OVERFLOW",1,32'sh7fff_ffff);
        mac("TC17_UNDERFLOW",-1,32'sh8000_0000);
        load("TC18_LOAD",2);
        for (int i=1; i<=10; i++)
            mac($sformatf("TC18_STREAM_%0d",i),8'(i),i*(i-1));
        $display("===== PE TEST SUMMARY =====");
        $display("TEST GROUPS: 18");
        $display("TOTAL CHECKS: %0d",passed+failed);
        $display("PASSED: %0d",passed);
        $display("FAILED: %0d",failed);
        if (failed != 0) $fatal(1,"PE VERIFICATION FAILED");
        $display("ALL PE TESTS PASSED");
        $finish;
    end
endmodule : tb_pe


    


