`ifndef TEST_SV
`define TEST_SV

import accelerator_pkg::*;

class test;
    env e;
    virtual compute_if vif;
    int num_rand_txns;

    function new(virtual compute_if vif, int num_rand_txns = 20);
        this.vif           = vif;
        this.num_rand_txns = num_rand_txns;
        e = new(vif, num_rand_txns);
    endfunction

    task run();
        $display("========================================================");
        $display("[TEST] Starting tb_compute_top (%0d random tiles)", num_rand_txns);
        $display("========================================================");
        e.run();
        $display("[TEST] Simulation complete.");
    endtask

endclass : test

`endif // TEST_SV