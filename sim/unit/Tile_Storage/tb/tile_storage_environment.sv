
import accelerator_pkg::*;

class tile_storage_environment;

    // Mailboxes
    mailbox #(tile_storage_txn) gen2drv;
    mailbox #(tile_storage_txn) mon2scb;

    // Verification Components
    tile_storage_generator  gen;
    tile_storage_driver     drv;
    tile_storage_monitor    mon;
    tile_storage_scoreboard scb;

    // Virtual Interface Handles
    virtual tile_storage_if.DRIVER  drv_vif;
    virtual tile_storage_if.MONITOR mon_vif;


    // Constructor
    function new(
        virtual tile_storage_if.DRIVER  drv_vif,
        virtual tile_storage_if.MONITOR mon_vif
    );

        this.drv_vif = drv_vif;
        this.mon_vif = mon_vif;

        // Create Mailboxes
        gen2drv = new();
        mon2scb = new();

        // Create Verification Components
        gen = new(gen2drv, 100);
        drv = new(drv_vif, gen2drv);
        mon = new(mon_vif, mon2scb);
        scb = new(mon2scb);

    endfunction : new


    // Environment Run Task
    task run();

        $display("");
        $display("______________________________________");
        $display("       TILE STORAGE ENVIRONMENT       ");
        $display("______________________________________");

        // Start Monitor and Scoreboard first
        fork
            mon.run();
            scb.run();
        join_none

        // Start Generator and Driver
        fork
            gen.run();
            drv.run();
        join

        // Wait for final transaction to pass through DUT
        @(mon_vif.mon_cb);
        @(mon_vif.mon_cb);

        // Stop Monitor after final transaction capture
        mon.stop = 1;

        // Send stop command to Scoreboard
        txn_stop_to_scoreboard();

        $display("[ENVIRONMENT] Test execution completed");

    endtask : run


    // Stop Scoreboard
    task txn_stop_to_scoreboard();

        tile_storage_txn stop_txn;

        stop_txn = new();
        stop_txn.stop = 1;

        mon2scb.put(stop_txn);

    endtask : txn_stop_to_scoreboard


    // Environment Report
    task report();

        scb.report();

    endtask : report

endclass : tile_storage_environment
