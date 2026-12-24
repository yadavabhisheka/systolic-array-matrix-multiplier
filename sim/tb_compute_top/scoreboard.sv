`ifndef SCOREBOARD_SV
`define SCOREBOARD_SV

import accelerator_pkg::*;

class scoreboard;
    mailbox #(compute_txn) mon2scb;

    // Shadow accumulator matching c_cache (32 tiles x 4x4 INT32)
    acc_t gold_c [32][4][4];

    // Counters
    int total_txns    = 0;
    int checked_tiles = 0;
    int pass_count    = 0;
    int fail_count    = 0;

    function new(mailbox #(compute_txn) mon2scb);
        this.mon2scb = mon2scb;
        for (int t = 0; t < 32; t++) begin
            for (int r = 0; r < 4; r++) begin
                for (int c = 0; c < 4; c++) begin
                    gold_c[t][r][c] = 32'sd0;
                end
            end
        end
    endfunction

    // Update golden accumulator and compare when is_last_k == 1
    task check_txn(compute_txn tr);
        int   tid;
        acc_t sum, expected_val, actual_val;
        bit   tile_ok;

        total_txns++;
        tid = int'(tr.c_tile_id);

        // 1. Update golden shadow C[tid]
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) begin
                if (tr.clear_accum)
                    gold_c[tid][r][c] = 32'sd0;

                sum = 32'sd0;
                // Compute dot product with edge zero-padding on k >= valid_k
                if ((r < int'(tr.valid_m)) && (c < int'(tr.valid_n))) begin
                    for (int k = 0; k < 4; k++) begin
                        if (k < int'(tr.valid_k)) begin
                            sum = sum + (32'(signed'(tr.A[r][k])) * 32'(signed'(tr.B[k][c])));
                        end
                    end
                end
                gold_c[tid][r][c] = gold_c[tid][r][c] + sum;
            end
        end

        // 2. Compare against DUT readout only on final K-chunk
        if (!tr.is_last_k) begin
            $display("[SCB] Accumulating intermediate K-chunk c_tile_id=%0d (clr=%0b, last_k=0)",
                     tid, tr.clear_accum);
            return;
        end

        checked_tiles++;
        tile_ok = 1'b1;

        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) begin
                // Edge masking for out-of-bounds output elements
                if ((r < int'(tr.valid_m)) && (c < int'(tr.valid_n))) begin
                    expected_val = gold_c[tid][r][c];
                    // ReLU gated strictly to final K-chunk
                    if (tr.relu_enable && (expected_val < 32'sd0))
                        expected_val = 32'sd0;
                end else begin
                    expected_val = 32'sd0;
                end

                actual_val = tr.actual_c[r][c];
                if (actual_val !== expected_val) begin
                    tile_ok = 1'b0;
                    $error("[SCB] MISMATCH c_tile_id=%0d [%0d][%0d] | exp=%0d got=%0d | dims=(%0dx%0dx%0d) relu=%0b",
                           tid, r, c, expected_val, actual_val,
                           tr.valid_m, tr.valid_k, tr.valid_n, tr.relu_enable);
                end
            end
        end

        if (tile_ok) begin
            pass_count++;
            $display("[SCB] PASS  tile #%0d (c_tile_id=%0d | dims=%0dx%0dx%0d | relu=%0b)",
                     checked_tiles, tid, tr.valid_m, tr.valid_k, tr.valid_n, tr.relu_enable);
        end else begin
            fail_count++;
        end
    endtask

    task run();
        compute_txn tr;
        forever begin
            mon2scb.get(tr);
            check_txn(tr);
        end
    endtask

    function void report();
        $display("========================================================");
        $display("[SCB] FINAL SCOREBOARD SUMMARY");
        $display("      Total K-chunks seen : %0d", total_txns);
        $display("      Final tiles checked : %0d", checked_tiles);
        $display("      PASSED              : %0d", pass_count);
        $display("      FAILED              : %0d", fail_count);
        $display("========================================================");
    endfunction

endclass : scoreboard

`endif // SCOREBOARD_SV