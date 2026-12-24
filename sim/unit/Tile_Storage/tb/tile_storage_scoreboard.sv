
import accelerator_pkg::*;

class tile_storage_scoreboard;

    // Monitor to Scoreboard Mailbox
    mailbox #(tile_storage_txn) mon2scb;

    // Transaction Handle
    tile_storage_txn txn;

    // Reference Memory Models
    logic [TILE_M*TILE_K*DATA_W-1:0] a_ref [0:511];
    logic [TILE_M*TILE_K*DATA_W-1:0] b_ref [0:511];
    acc_t c_ref [0:511];

    // Track Initialized Memory Locations
    bit a_valid [0:511];
    bit b_valid [0:511];
    bit c_valid [0:511];

    // Scoreboard Statistics
    int total_checks;
    int errors;
    int skipped_checks;


    // Constructor
    function new(mailbox #(tile_storage_txn) mon2scb);

        this.mon2scb = mon2scb;

        total_checks   = 0;
        errors         = 0;
        skipped_checks = 0;

        // Initialize reference-memory validity
        for (int i = 0; i < 512; i++) begin
            a_valid[i] = 0;
            b_valid[i] = 0;
            c_valid[i] = 0;
        end

    endfunction : new


    // Scoreboard Run Task
    task run();

        forever begin

            // Receive observed transaction from Monitor
            mon2scb.get(txn);

            // STOP COMMAND CHECK
            if (txn.stop) begin
                $display("[SCOREBOARD] Received stop command");
                break;
            end


            // --------------------------------
            // A CACHE READ CHECK
            // --------------------------------
            if (txn.a_rd_en) begin

                if (a_valid[txn.a_rd_addr]) begin

                    total_checks++;

                    if (txn.a_rd_data !== a_ref[txn.a_rd_addr]) begin
                        errors++;

                        $display("[ERROR] A CACHE READ MISMATCH");
                        $display("Address  : %0d", txn.a_rd_addr);
                        $display("Expected : %h", a_ref[txn.a_rd_addr]);
                        $display("Actual   : %h", txn.a_rd_data);
                    end
                    else begin
                        $display("[PASS] A CACHE READ | Address = %0d",
                                 txn.a_rd_addr);
                    end

                end
                else begin
                    skipped_checks++;
                    $display("[SKIP] A CACHE READ from unwritten address %0d",
                             txn.a_rd_addr);
                end

            end


            // --------------------------------
            // B CACHE READ CHECK
            // --------------------------------
            if (txn.b_rd_en) begin

                if (b_valid[txn.b_rd_addr]) begin

                    total_checks++;

                    if (txn.b_rd_data !== b_ref[txn.b_rd_addr]) begin
                        errors++;

                        $display("[ERROR] B CACHE READ MISMATCH");
                        $display("Address  : %0d", txn.b_rd_addr);
                        $display("Expected : %h", b_ref[txn.b_rd_addr]);
                        $display("Actual   : %h", txn.b_rd_data);
                    end
                    else begin
                        $display("[PASS] B CACHE READ | Address = %0d",
                                 txn.b_rd_addr);
                    end

                end
                else begin
                    skipped_checks++;
                    $display("[SKIP] B CACHE READ from unwritten address %0d",
                             txn.b_rd_addr);
                end

            end


            // --------------------------------
            // C CACHE READ CHECK
            // --------------------------------
            if (txn.c_rd_en) begin

                if (c_valid[txn.c_rd_addr]) begin

                    total_checks++;

                    if (txn.c_rd_data !== c_ref[txn.c_rd_addr]) begin
                        errors++;

                        $display("[ERROR] C CACHE READ MISMATCH");
                        $display("Address  : %0d", txn.c_rd_addr);
                        $display("Expected : %h", c_ref[txn.c_rd_addr]);
                        $display("Actual   : %h", txn.c_rd_data);
                    end
                    else begin
                        $display("[PASS] C CACHE READ | Address = %0d",
                                 txn.c_rd_addr);
                    end

                end
                else begin
                    skipped_checks++;
                    $display("[SKIP] C CACHE READ from unwritten address %0d",
                             txn.c_rd_addr);
                end

            end


            // --------------------------------
            // A/B COMMON WRITE UPDATE
            // --------------------------------
            // Update after read checks to model
            // synchronous read-first behavior.
            if (txn.wr_en) begin

                case (txn.wr_target)

                    TARGET_A: begin
                        a_ref[txn.wr_addr]   = txn.wr_data;
                        a_valid[txn.wr_addr] = 1;
                    end

                    TARGET_B: begin
                        b_ref[txn.wr_addr]   = txn.wr_data;
                        b_valid[txn.wr_addr] = 1;
                    end

                    default: begin
                        $display("[ERROR] Invalid write target");
                        errors++;
                    end

                endcase

            end


            // --------------------------------
            // C CACHE WRITE UPDATE
            // --------------------------------
            if (txn.c_wr_en) begin
                c_ref[txn.c_wr_addr]   = txn.c_wr_data;
                c_valid[txn.c_wr_addr] = 1;
            end

        end

        $display("[SCOREBOARD] Checking completed");

    endtask : run


    // Scoreboard Report
    task report();

        $display("");
        $display("______________________________________");
        $display("       TILE STORAGE SCOREBOARD        ");
        $display("______________________________________");
        $display("Total Checks  : %0d", total_checks);
        $display("Errors        : %0d", errors);
        $display("Skipped Reads : %0d", skipped_checks);
        $display("--------------------------------------");

        if (errors == 0)
            $display("RESULT : PASS");
        else
            $display("RESULT : FAIL");

        $display("______________________________________");

    endtask : report

endclass : tile_storage_scoreboard
