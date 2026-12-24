`ifndef ENV_SV
`define ENV_SV

import accelerator_pkg::*;

class env;
    generator  gen;
    driver     drv;
    monitor    mon;
    scoreboard scb;

    mailbox #(compute_txn) gen2drv;
    mailbox #(compute_txn) mon2scb;

    virtual compute_if vif;
    int num_rand_txns;

    function new(virtual compute_if vif, int num_rand_txns = 20);
        this.vif           = vif;
        this.num_rand_txns = num_rand_txns;

        gen2drv = new();
        mon2scb = new();

        gen = new(gen2drv, num_rand_txns);
        drv = new(vif, gen2drv);
        mon = new(vif, mon2scb);
        scb = new(mon2scb);
    endfunction

    task run();
        // Directed transactions:
        //   gen_identity()             -> 1 final tile
        //   gen_extremes_relu()        -> 2 final tiles
        //   gen_multi_k()              -> 4 chunks (1 final tile)
        //   gen_edge_tiles()           -> 3 final tiles
        //   gen_multi_c_independence() -> 4 chunks (2 final tiles)
        //   gen_random()               -> num_rand_txns final tiles
        int expected_final_tiles = 1 + 2 + 1 + 3 + 2 + num_rand_txns;

        // 1. Reset DUT before starting traffic
        drv.reset_dut();

        // 2. Launch driver, monitor, and scoreboard in background
        fork
            drv.run();
            mon.run();
            scb.run();
        join_none

        // 3. Run generator to completion
        gen.run();

        // 4. Wait until scoreboard checks every final tile (or timeout)
        fork
            begin
                wait (scb.checked_tiles == expected_final_tiles);
            end
            begin
                repeat (20000) @(posedge vif.clk);
                $error("[ENV] TIMEOUT! Checked %0d / %0d final tiles.",
                       scb.checked_tiles, expected_final_tiles);
            end
        join_any
        disable fork;

        // Allow 10 extra idle cycles before final summary
        repeat (10) @(posedge vif.clk);
        scb.report();
    endtask

endclass : env

`endif // ENV_SV