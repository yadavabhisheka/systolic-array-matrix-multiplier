
import accelerator_pkg::*;

class tile_loader_gen;

    mailbox #(tile_loader_txn) gen2drv;

    bit generation_done;

    function new(mailbox #(tile_loader_txn) gen2drv);

        this.gen2drv = gen2drv;
        generation_done = 0;

    endfunction


    // GENERATOR TASK
    task run();

        tile_loader_txn txn;

        $display("________________________________________________");
        $display("              TILE LOADER GENERATOR             ");
        $display("________________________________________________");


        // TC1 - RESET
        txn = new();

        txn.rst = 1;
        txn.start_tile = 0;

        gen2drv.put(txn);


        // TC2 - FSM AND TC3 - MEMORY ADDRESS
        // TC4 - PRELOAD
        // TC5 - B PADDING
        // TC6 - ACTIVATION SKEW
        // TC7 - COMPLETION

        repeat (6) begin

            txn = new();

            if (!txn.randomize() with {

                rst == 0;
                start_tile == 1;

                valid_m inside {[1:4]};
                valid_n inside {[1:4]};
                valid_k inside {[1:4]};

            }) begin

                $display("ERROR: Randomization failed");
                $finish;

            end

            gen2drv.put(txn);

        end


        // END OF TEST TRANSACTION
        txn = new();

        txn.end_of_test = 1'b1;

        gen2drv.put(txn);

        generation_done = 1;

        $display("________________________________________________");
        $display("           GENERATION COMPLETED                 ");
        $display("________________________________________________");

    endtask

endclass : tile_loader_gen
