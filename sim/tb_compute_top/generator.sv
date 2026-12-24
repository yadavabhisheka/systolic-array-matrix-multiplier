`ifndef GENERATOR_SV
`define GENERATOR_SV
import accelerator_pkg::*;
class generator;
    mailbox #(compute_txn) gen2drv;
    int num_rand_txns = 20;
    event drv_done;

    function new(mailbox #(compute_txn) gen2drv, int num_rand_txns = 20);
        this.num_rand_txns = num_rand_txns;
        this.gen2drv = gen2drv;
    endfunction 

    task send_txn(compute_txn tr);
    begin
        tr.pack_all();
        gen2drv.put(tr.copy());
    end
    endtask
// 1. 4x4 Identity Sanity
    task gen_identity();
        compute_txn tr = new("ID_SANITY");
        tr.valid_m     = 3'd4;
        tr.valid_n     = 3'd4;
        tr.valid_k     = 3'd4;
        tr.rd_bank     = 1'b0;
        tr.a_tile_id   = 8'd0;
        tr.b_tile_id   = 8'd0;
        tr.c_tile_id   = 5'd0;
        tr.clear_accum = 1'b1;
        tr.is_last_k   = 1'b1;
        tr.relu_enable = 1'b0;

        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) begin
                tr.A[r][c] = 8'(r * 4 + c + 1);
                tr.B[r][c] = (r == c) ? 8'sd1 : 8'sd0;
            end
        end
        send_txn(tr);
    endtask

    // 2. INT8 -128/+127 Boundary + ReLU Gating
    task gen_extremes_relu();
        for (int i = 0; i < 2; i++) begin
            compute_txn tr = new((i == 0) ? "EXTREMES_RELU_OFF" : "EXTREMES_RELU_ON");
            tr.valid_m     = 3'd4;
            tr.valid_n     = 3'd4;
            tr.valid_k     = 3'd4;
            tr.rd_bank     = 1'b0;
            tr.a_tile_id   = 8'd1;
            tr.b_tile_id   = 8'd1;
            tr.c_tile_id   = (i == 0) ? 5'd1 : 5'd2;
            tr.clear_accum = 1'b1;
            tr.is_last_k   = 1'b1;
            tr.relu_enable = i[0];

            for (int r = 0; r < 4; r++) begin
                for (int c = 0; c < 4; c++) begin
                    if (r == 3 && c == 3) begin
                        tr.A[r][c] = 8'sd0;
                        tr.B[r][c] = 8'sd0;
                    end else begin
                        tr.A[r][c] = ((r + c) % 2 == 0) ? 8'sd127 : -8'sd128;
                        tr.B[r][c] = (r % 2 == 0)       ? 8'sd127 : -8'sd128;
                    end
                end
            end
            send_txn(tr);
        end
    endtask

    // 3. 4-Chunk Multi-K Accumulation (No Intermediate ReLU Clipping)
    task gen_multi_k();
        for (int k_idx = 0; k_idx < 4; k_idx++) begin
            compute_txn tr = new($sformatf("MULTI_K_%0d", k_idx));
            assert(tr.randomize() with {
                valid_m     == 3'd4;
                valid_n     == 3'd4;
                valid_k     == 3'd4;
                rd_bank     == k_idx[0];
                a_tile_id   == k_idx[7:0];
                b_tile_id   == k_idx[7:0];
                c_tile_id   == 5'd3;
                clear_accum == (k_idx == 0);
                is_last_k   == (k_idx == 3);
                relu_enable == 1'b1;
            });
            send_txn(tr);
        end
    endtask

    // 4. Rectangular Edge-Tile Zero-Padding & Output Masking
    task gen_edge_tiles();
        int m_list[3] = '{3, 1, 2};
        int k_list[3] = '{2, 4, 3};
        int n_list[3] = '{1, 3, 2};

        for (int i = 0; i < 3; i++) begin
            compute_txn tr = new($sformatf("EDGE_%0dx%0dx%0d", m_list[i], k_list[i], n_list[i]));
            assert(tr.randomize() with {
                valid_m     == m_list[i];
                valid_k     == k_list[i];
                valid_n     == n_list[i];
                rd_bank     == 1'b0;
                c_tile_id   == 5'(4 + i);
                clear_accum == 1'b1;
                is_last_k   == 1'b1;
                relu_enable == 1'b0;
            });
            send_txn(tr);
        end
    endtask

    // 5. Multiple c_tile_id Independence
    task gen_multi_c_independence();
        // Chunk 0 (clear_accum=1, is_last_k=0) for tiles 10 and 11
        for (int t = 10; t <= 11; t++) begin
            compute_txn tr = new($sformatf("MULTI_C_T%0d_K0", t));
            assert(tr.randomize() with {
                valid_m     == 3'd4;
                valid_n     == 3'd4;
                valid_k     == 3'd4;
                rd_bank     == 1'b0;
                c_tile_id   == t[4:0];
                clear_accum == 1'b1;
                is_last_k   == 1'b0;
                relu_enable == 1'b0;
            });
            send_txn(tr);
        end

        // Chunk 1 (clear_accum=0, is_last_k=1) for tiles 10 and 11
        for (int t = 10; t <= 11; t++) begin
            compute_txn tr = new($sformatf("MULTI_C_T%0d_K1", t));
            assert(tr.randomize() with {
                valid_m     == 3'd4;
                valid_n     == 3'd4;
                valid_k     == 3'd4;
                rd_bank     == 1'b1;
                c_tile_id   == t[4:0];
                clear_accum == 1'b0;
                is_last_k   == 1'b1;
                relu_enable == 1'b0;
            });
            send_txn(tr);
        end
    endtask

    // 6. Constrained-Random Regression
    task gen_random();
        repeat (num_rand_txns) begin
            compute_txn tr = new("RAND");
            assert(tr.randomize() with {
                clear_accum == 1'b1;
                is_last_k   == 1'b1;
            });
            send_txn(tr);
        end
    endtask

    // Run all directed + random scenarios
    task run();
        gen_identity();
        gen_extremes_relu();
        gen_multi_k();
        gen_edge_tiles();
        gen_multi_c_independence();
        gen_random();
        $display("[GEN] Finished generating all directed + %0d random transactions.", num_rand_txns);
    endtask

endclass
`endif //GENERATOR_SV