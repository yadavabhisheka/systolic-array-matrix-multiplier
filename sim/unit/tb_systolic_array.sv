`timescale 1ns/1ps

import accelerator_pkg::*;
interface sa_if(input logic clk);

        logic rst;
        logic acc_clear;
        logic weight_load;
        logic mac_enable;

        logic [TILE_M*DATA_W-1:0] act_in_flat;
        logic [TILE_M-1:0] valid_in;

        logic [TILE_N*ACC_W-1:0] psum_seed_flat;

        logic [TILE_M*TILE_N*DATA_W-1:0] weight_flat;

        logic [TILE_N*ACC_W-1:0] c_out_flat;
        logic [TILE_N-1:0] c_valid_out;
     
// Drive inputs and sample outputs at negedge.
        clocking cb @(negedge clk);
            default input #1step output #0;

            output rst;
            output acc_clear;
            output weight_load;
            output mac_enable;

            output act_in_flat;
            output valid_in;
            output psum_seed_flat;
            output weight_flat;

            input c_out_flat;
            input c_valid_out;

        endclocking

    endinterface

module tb_systolic_array;

        //================================================
    // 1. CLOCK
    //================================================

    logic clk;

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end
    //================================================
    // 3. INTERFACE INSTANCE
    //================================================

    sa_if intf(clk);


    //================================================
    // 4. DUT INSTANTIATION
    //================================================

    systolic_array dut (
        .clk           (clk),
        .rst           (intf.rst),
        .acc_clear     (intf.acc_clear),
        .weight_load   (intf.weight_load),
        .mac_enable    (intf.mac_enable),

        .act_in_flat   (intf.act_in_flat),
        .valid_in      (intf.valid_in),
        .psum_seed_flat(intf.psum_seed_flat),
        .weight_flat   (intf.weight_flat),

        .c_out_flat    (intf.c_out_flat),
        .c_valid_out   (intf.c_valid_out)
    );


    //================================================
    // 5. TEST COUNTERS
    //================================================

    integer pass_count = 0;
    integer fail_count = 0;


    //================================================
    // 6. TASK: DISPLAY TEST RESULT
    //================================================

    task automatic report_result(input string test_name,
                                 input logic test_pass);

        begin
            if (test_pass) begin
                $display("PASS : %s", test_name);
                pass_count = pass_count + 1;
            end
            else begin
                $display("FAIL : %s", test_name);
                fail_count = fail_count + 1;
            end
        end

    endtask


    //================================================
    // 7. TASK: RESET
    //================================================

    task automatic apply_reset;

        begin
            intf.cb.rst            <= 1'b1;
            intf.cb.acc_clear      <= 1'b0;
            intf.cb.weight_load    <= 1'b0;
            intf.cb.mac_enable     <= 1'b0;

            intf.cb.act_in_flat    <= '0;
            intf.cb.valid_in       <= '0;
            intf.cb.psum_seed_flat <= '0;
            intf.cb.weight_flat    <= '0;

            repeat (2) @(intf.cb);

            intf.cb.rst <= 1'b0;

            @(intf.cb);

        end

    endtask


    //================================================
    // 8. TASK: LOAD WEIGHTS
    //================================================

    task automatic load_weights;

        integer r, c;

        begin

            intf.cb.weight_flat <= '0;

            // Load identity matrix into every PE.
            // Weight = 1 on diagonal, otherwise 0.

            for (r = 0; r < TILE_M; r = r + 1) begin
                for (c = 0; c < TILE_N; c = c + 1) begin

                    if (r == c)
                        intf.cb.weight_flat[
                            ((r*TILE_N+c)*DATA_W) +: DATA_W
                        ] <= 8'sd1;

                    else
                        intf.cb.weight_flat[
                            ((r*TILE_N+c)*DATA_W) +: DATA_W
                        ] <= 8'sd0;

                end
            end

            intf.cb.weight_load <= 1'b1;

            @(intf.cb);

            intf.cb.weight_load <= 1'b0;

            @(intf.cb);

        end

    endtask


    //================================================
    // 9. TASK: CHECK OUTPUT VALID
    //================================================

    task automatic check_valid(input logic [TILE_N-1:0] expected_valid,
                               input string test_name);

        logic test_pass;

        begin

            test_pass = (intf.cb.c_valid_out === expected_valid);

            if (!test_pass) begin
                $display("Expected valid = %b", expected_valid);
                $display("Actual valid   = %b", intf.cb.c_valid_out);
            end

            report_result(test_name, test_pass);

        end

    endtask


    //================================================
    // 10. TASK: CHECK BOTTOM-ROW OUTPUT
    //================================================

    task automatic check_output(
        input integer index,
        input integer expected_value,
        input string test_name
    );

        logic test_pass;
        acc_t actual_value;

        begin

            actual_value = $signed(
                intf.cb.c_out_flat[index*ACC_W +: ACC_W]
            );

            test_pass = (actual_value === acc_t'(expected_value));

            if (!test_pass) begin
                $display("Output index   = %0d", index);
                $display("Expected value = %0d", expected_value);
                $display("Actual value   = %0d", actual_value);
            end

            report_result(test_name, test_pass);

        end

    endtask


    //================================================
    // 11. TEST SA_TC01: RESET
    //================================================

    task automatic SA_TC01;

        begin

            $display("\n========== SA_TC01 : RESET ==========");

            apply_reset();

            check_valid(4'b0000, "Reset clears valid outputs");

            check_output(0, 0, "Reset clears output 0");
            check_output(1, 0, "Reset clears output 1");
            check_output(2, 0, "Reset clears output 2");
            check_output(3, 0, "Reset clears output 3");

        end

    endtask


    //================================================
    // 12. TEST SA_TC02: UNLOAD / INVALID INPUT
    //================================================

    task automatic SA_TC02;

        begin

            $display("\n========== SA_TC02 : UNLOAD ==========");

            apply_reset();

            // No valid input is supplied.
            intf.cb.valid_in    <= 4'b0000;
            intf.cb.act_in_flat <= '0;

            intf.cb.mac_enable <= 1'b1;

            repeat (6) @(intf.cb);

            check_valid(4'b0000, "Invalid input does not assert valid");

            intf.cb.mac_enable <= 1'b0;

        end

    endtask


    //================================================
    // 13. TEST SA_TC03: IDENTITY WEIGHTS
    //================================================

    task automatic SA_TC03;

        begin

            $display("\n========== SA_TC03 : IDENTITY ==========");

            apply_reset();

            load_weights();

            // Verify that no output is marked valid
            // immediately after loading weights.

            check_valid(4'b0000, "Identity weight loading");

        end

    endtask


    //================================================
    // 14. TEST SA_TC04: SIGNED 4x4 MAC
    //================================================

    task automatic SA_TC04;

        begin

            $display("\n========== SA_TC04 : SIGNED MAC ==========");

            apply_reset();

            load_weights();

            // Signed activations:
            // Row 0 =  5
            // Row 1 = -3
            // Row 2 =  7
            // Row 3 = -2

            intf.cb.act_in_flat <= {
                -8'sd2,
                8'sd7,
                -8'sd3,
                8'sd5
            };

            intf.cb.valid_in <= 4'b1111;

            intf.cb.psum_seed_flat <= '0;

            intf.cb.mac_enable <= 1'b1;

            // Allow data to propagate through the array.
            repeat (8) @(intf.cb);

            $display("Bottom row output = %0d %0d %0d %0d",
                $signed(intf.cb.c_out_flat[31:0]),
                $signed(intf.cb.c_out_flat[63:32]),
                $signed(intf.cb.c_out_flat[95:64]),
                $signed(intf.cb.c_out_flat[127:96])
            );

            // This test displays the observed result.
            // A full mathematical 4x4 matrix comparison
            // requires a defined input-skew and K-cycle
            // stimulus schedule for this particular array.

            intf.cb.mac_enable <= 1'b0;
            intf.cb.valid_in <= '0;

        end

    endtask


    //================================================
    // 15. TEST SA_TC05: PSUM SEED
    //================================================

    task automatic SA_TC05;

        begin

            $display("\n========== SA_TC05 : PSUM SEED ==========");

            apply_reset();

            load_weights();

            // Apply seed values to the top PE row.
            intf.cb.psum_seed_flat <= {
                32'sd40,
                32'sd30,
                32'sd20,
                32'sd10
            };

            intf.cb.valid_in <= 4'b0000;
            intf.cb.mac_enable <= 1'b0;

            repeat (5) @(intf.cb);

            $display("PSUM seed test output = %0d %0d %0d %0d",
                $signed(intf.cb.c_out_flat[31:0]),
                $signed(intf.cb.c_out_flat[63:32]),
                $signed(intf.cb.c_out_flat[95:64]),
                $signed(intf.cb.c_out_flat[127:96])
            );

        end

    endtask


    //================================================
    // 16. TEST SA_TC06: MAC DISABLED
    //================================================

    task automatic SA_TC06;

        begin

            $display("\n========== SA_TC06 : MAC DISABLED ==========");

            apply_reset();

            load_weights();

            intf.cb.mac_enable <= 1'b0;

            intf.cb.act_in_flat <= {
                8'sd4,
                8'sd3,
                8'sd2,
                8'sd1
            };

            intf.cb.valid_in <= 4'b1111;

            repeat (6) @(intf.cb);

            // MAC operation is disabled, but the PE's
            // activation and valid signals still propagate.
            // Therefore this is not a complete pipeline stall.

            $display("Valid output with MAC disabled = %b",
                     intf.cb.c_valid_out);

            intf.cb.valid_in <= '0;

        end

    endtask


    //================================================
    // 17. TEST SA_TC07: ACCUMULATOR CLEAR
    //================================================

    task automatic SA_TC07;

        begin

            $display("\n========== SA_TC07 : ACC CLEAR ==========");

            apply_reset();

            load_weights();

            intf.cb.mac_enable <= 1'b1;

            intf.cb.act_in_flat <= {
                8'sd4,
                8'sd3,
                8'sd2,
                8'sd1
            };

            intf.cb.valid_in <= 4'b1111;

            repeat (3) @(intf.cb);

            // Clear all PE accumulators and valid pipelines.
            intf.cb.acc_clear <= 1'b1;

            @(intf.cb);

            intf.cb.acc_clear <= 1'b0;

            check_valid(4'b0000, "ACC clear resets valid outputs");

            check_output(0, 0, "ACC clear resets output 0");
            check_output(1, 0, "ACC clear resets output 1");
            check_output(2, 0, "ACC clear resets output 2");
            check_output(3, 0, "ACC clear resets output 3");

            intf.cb.valid_in <= '0;
            intf.cb.mac_enable <= 1'b0;

        end

    endtask


    //================================================
    // 18. TEST SA_TC08: BACK-TO-BACK MATRICES
    //================================================

    task automatic SA_TC08;

        begin

            $display("\n========== SA_TC08 : BACK-TO-BACK ==========");

            apply_reset();

            load_weights();

            // First input set.
            intf.cb.mac_enable <= 1'b1;

            intf.cb.act_in_flat <= {
                8'sd4,
                8'sd3,
                8'sd2,
                8'sd1
            };

            intf.cb.valid_in <= 4'b1111;

            repeat (5) @(intf.cb);

            // Clear the array before the next matrix.
            // Weight registers are retained by acc_clear.
            intf.cb.acc_clear <= 1'b1;

            @(intf.cb);

            intf.cb.acc_clear <= 1'b0;

            // Second input set.
            intf.cb.act_in_flat <= {
                -8'sd4,
                -8'sd3,
                -8'sd2,
                -8'sd1
            };

            intf.cb.valid_in <= 4'b1111;

            repeat (6) @(intf.cb);

            $display("Second matrix output = %0d %0d %0d %0d",
                $signed(intf.cb.c_out_flat[31:0]),
                $signed(intf.cb.c_out_flat[63:32]),
                $signed(intf.cb.c_out_flat[95:64]),
                $signed(intf.cb.c_out_flat[127:96])
            );

            intf.cb.valid_in <= '0;
            intf.cb.mac_enable <= 1'b0;

        end

    endtask


    //================================================
    // 19. MAIN TEST SEQUENCE
    //================================================

    initial begin

        $display("\n========================================");
        $display("       SYSTOLIC ARRAY TESTBENCH");
        $display("========================================");

        // Initialize interface signals.
        intf.rst            = 1'b0;
        intf.acc_clear      = 1'b0;
        intf.weight_load    = 1'b0;
        intf.mac_enable     = 1'b0;

        intf.act_in_flat    = '0;
        intf.valid_in       = '0;
        intf.psum_seed_flat = '0;
        intf.weight_flat    = '0;

        // Execute all test cases.
        SA_TC01();
        SA_TC02();
        SA_TC03();
        SA_TC04();
        SA_TC05();
        SA_TC06();
        SA_TC07();
        SA_TC08();

        // Final summary.
        $display("\n========================================");
        $display("             TEST SUMMARY");
        $display("========================================");

        $display("Passed tests : %0d", pass_count);
        $display("Failed tests : %0d", fail_count);

        if (fail_count == 0)
            $display("ALL CHECKED TESTS PASSED");
        else
            $display("SOME CHECKED TESTS FAILED");

        $display("========================================");

        #20;
        $finish;

    end

endmodule
