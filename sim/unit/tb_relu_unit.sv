`timescale 1ns/1ps

module tb_relu_unit;
    import accelerator_pkg::*;

    logic signed [ACC_W-1:0] data_in, data_out;
    logic relu_enable, is_last_k;
    int passed = 0, failed = 0;

    relu_unit dut(.data_in(data_in),.relu_enable(relu_enable),.is_last_k(is_last_k),.data_out(data_out));
    
    task automatic check_relu(
        input string name, acc_t value,
        input logic enable_i, last_i,
        input acc_t expected
    );
        data_in = value;
        relu_enable = enable_i;
        is_last_k = last_i;
        #10;

    if (data_out === expected) begin
        passed++;
        $display("PASS %s: in=%0d enable=%b last_k=%b out=%0d",
        name, data_in, relu_enable, is_last_k, data_out);
    end else begin
        failed++;
        $error("FAIL %s: expected=%0d actual=%0d",name,expected, data_out);
    end
endtask

    initial begin
        check_relu("TC01 Positive pass", 25, 1, 1, 25);
        check_relu("TC02 Negative clamp", -25, 1, 1, 0);
        check_relu("TC03 Disabled bypass", -25, 0, 1, -25);
        check_relu("TC04 Non-final bypass", -25, 1, 0, -25);
        check_relu("TC05 Both disabled", -25, 0, 0, -25);
        check_relu("TC06 Zero enabled", 0, 1, 1, 0);
        check_relu("TC07 Zero bypass", 0, 0, 0, 0);
        check_relu("TC08 Positive disabled", 50, 0, 1, 50);
        check_relu("TC09 positive non-final", 50, 1, 0, 50);
        check_relu("TC10 Positive both disabled", 50, 0, 0, 50);
        check_relu("TC11 INT32 minimum clamp", 32'sh80000000, 1, 1, 0);
        check_relu("TC12 INT32 maximum pass", 32'sh7fffffff, 1, 1, 32'sh7fffffff);
        check_relu("TC13 INT32 minimum bypass",32'sh80000000, 1, 0, 32'sh80000000 );

    $display("===== RELU TEST SUMMARY ====");
    $display("TOTAL: %0d", passed + failed);
    $display("PASSED: %0d", passed);
    $display("FAILED: %0d", failed); 
    if(failed == 0) begin
        $display("ALL RELU TEST PASSED");
        $finish;
    end else $fatal(1, "RELU VERIFICATION FAILED");
    end
endmodule : tb_relu_unit   
    
    

      
