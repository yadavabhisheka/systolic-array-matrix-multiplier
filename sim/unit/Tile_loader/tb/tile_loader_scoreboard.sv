
import accelerator_pkg::*;

class tile_loader_scoreboard;

    mailbox #(tile_loader_txn) mon2scb;

    tile_loader_txn txn;

    typedef enum logic [1:0] {
        ST_IDLE,
        ST_PRELOAD,
        ST_WAVE
    } loader_state_e;

    loader_state_e expected_state;

    bit [127:0] expected_a_tile;

    bit [TILE_M*TILE_N*DATA_W-1:0] expected_b_padded;

    bit [TILE_M*DATA_W-1:0] expected_act_skew;

    bit [TILE_M-1:0] expected_act_valid;

    int expected_wave_step;

    int pass_count;
    int error_count;

    bit scoreboard_done;


    // CONSTRUCTOR
    function new(mailbox #(tile_loader_txn) mon2scb);

        this.mon2scb = mon2scb;

        expected_state = ST_IDLE;
        expected_a_tile = '0;
        expected_wave_step = 0;

        pass_count = 0;
        error_count = 0;

        scoreboard_done = 0;

    endfunction


    // SCOREBOARD TASK
    task run();

        $display("________________________________________________");
        $display("             TILE LOADER SCOREBOARD             ");
        $display("________________________________________________");

        forever begin

            mon2scb.get(txn);

            // END OF TEST
            if (txn.end_of_test) begin

                display();

                scoreboard_done = 1'b1;

                break;

            end


            // RESET MODEL
            if (txn.rst) begin

                expected_state = ST_IDLE;
                expected_a_tile = '0;
                expected_wave_step = 0;

            end


            // EXPECTED MEMORY ADDRESSES
            if (txn.a_rd_addr !== {txn.rd_bank, txn.a_tile_id}) begin

                $display("ERROR: A read address mismatch");
                error_count++;

            end

            if (txn.b_rd_addr !== {txn.rd_bank, txn.b_tile_id}) begin

                $display("ERROR: B read address mismatch");
                error_count++;

            end


            // EXPECTED MEMORY ENABLES
            if (txn.a_rd_en !==
                ((expected_state == ST_IDLE) && txn.start_tile)) begin

                $display("ERROR: A read enable mismatch");
                error_count++;

            end

            if (txn.b_rd_en !==
                ((expected_state == ST_IDLE) && txn.start_tile)) begin

                $display("ERROR: B read enable mismatch");
                error_count++;

            end


            // EXPECTED STATUS AND CONTROL
            if (txn.loader_busy !== (expected_state != ST_IDLE)) begin

                $display("ERROR: loader_busy mismatch");
                error_count++;

            end

            if (txn.weight_load !== (expected_state == ST_PRELOAD)) begin

                $display("ERROR: weight_load mismatch");
                error_count++;

            end

            if (txn.mac_enable !== (expected_state == ST_WAVE)) begin

                $display("ERROR: mac_enable mismatch");
                error_count++;

            end

            if (txn.wave_done !==
                ((expected_state == ST_WAVE) &&
                 (expected_wave_step == 10))) begin

                $display("ERROR: wave_done mismatch");
                error_count++;

            end


            // EXPECTED B PADDING
            expected_b_padded = '0;

            for (int k = 0; k < 4; k++) begin

                for (int c = 0; c < 4; c++) begin

                    if ((k < txn.valid_k) && (c < txn.valid_n)) begin

                        expected_b_padded[((k*4+c)*8)+:8] =
                            txn.b_rd_data[((k*4+c)*8)+:8];

                    end

                end

            end

            if (txn.b_padded_flat !== expected_b_padded) begin

                $display("ERROR: B padding mismatch");
                error_count++;

            end


            // EXPECTED ACTIVATION SKEW
            expected_act_skew = '0;
            expected_act_valid = '0;

            if (expected_state == ST_WAVE) begin

                for (int r = 0; r < TILE_M; r++) begin

                    if ((expected_wave_step >= r) &&
                        (expected_wave_step < (r + TILE_K)) &&
                        (r < txn.valid_m) &&
                        ((expected_wave_step-r) < txn.valid_k)) begin

                        expected_act_skew[(r*DATA_W)+:DATA_W] =
                            expected_a_tile[
                                ((r*TILE_K +
                                (expected_wave_step-r))*DATA_W)+:DATA_W
                            ];

                        expected_act_valid[r] = 1'b1;

                    end

                end

            end

            if (txn.act_skew_flat !== expected_act_skew) begin

                $display("ERROR: Activation skew mismatch");
                error_count++;

            end

            if (txn.act_valid_out !== expected_act_valid) begin

                $display("ERROR: Activation valid mismatch");
                error_count++;

            end


            // UPDATE REFERENCE MODEL
            case (expected_state)

                ST_IDLE: begin

                    if (txn.start_tile)
                        expected_state = ST_PRELOAD;

                end

                ST_PRELOAD: begin

                    expected_a_tile = txn.a_rd_data;
                    expected_wave_step = 0;
                    expected_state = ST_WAVE;

                end

                ST_WAVE: begin

                    if (expected_wave_step == 10) begin

                        expected_wave_step = 0;
                        expected_state = ST_IDLE;

                    end
                    else begin

                        expected_wave_step++;

                    end

                end

                default: begin

                    expected_state = ST_IDLE;

                end

            endcase


            if (error_count == 0)
                pass_count++;

        end

    endtask


    // DISPLAY SCOREBOARD
    function void display();

        $display("________________________________________________");
        $display("             TILE LOADER SCOREBOARD             ");
        $display("________________________________________________");

        $display("PASS COUNT  = %0d", pass_count);
        $display("ERROR COUNT = %0d", error_count);

        $display("________________________________________________");

    endfunction

endclass : tile_loader_scoreboard
