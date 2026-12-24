
import accelerator_pkg::*;

class tile_storage_monitor;

    // Virtual Interface
    virtual tile_storage_if.MONITOR vif;

    // Monitor to Scoreboard Mailbox
    mailbox #(tile_storage_txn) mon2scb;

    // Transaction Handle
    tile_storage_txn txn;

    // Stop Flag
    bit stop;


    // Constructor
    function new(
        virtual tile_storage_if.MONITOR vif,
        mailbox #(tile_storage_txn) mon2scb
    );

        this.vif = vif;
        this.mon2scb = mon2scb;

        stop = 0;

    endfunction : new


    // Monitor Run Task
    task run();

        while (!stop) begin

            // Wait for Monitor Clocking Block
            @(vif.mon_cb);

            // Create New Transaction Object
            txn = new();

            // A/B COMMON WRITE
            txn.wr_en     = vif.mon_cb.wr_en;
            txn.wr_target = vif.mon_cb.wr_target;
            txn.wr_addr   = vif.mon_cb.wr_addr;
            txn.wr_data   = vif.mon_cb.wr_data;

            // A CACHE READ
            txn.a_rd_en   = vif.mon_cb.a_rd_en;
            txn.a_rd_addr = vif.mon_cb.a_rd_addr;
            txn.a_rd_data = vif.mon_cb.a_rd_data;

            // B CACHE READ
            txn.b_rd_en   = vif.mon_cb.b_rd_en;
            txn.b_rd_addr = vif.mon_cb.b_rd_addr;
            txn.b_rd_data = vif.mon_cb.b_rd_data;

            // C CACHE WRITE
            txn.c_wr_en   = vif.mon_cb.c_wr_en;
            txn.c_wr_addr = vif.mon_cb.c_wr_addr;
            txn.c_wr_data = vif.mon_cb.c_wr_data;

            // C CACHE READ
            txn.c_rd_en   = vif.mon_cb.c_rd_en;
            txn.c_rd_addr = vif.mon_cb.c_rd_addr;
            txn.c_rd_data = vif.mon_cb.c_rd_data;

            // Send Observed Transaction to Scoreboard
            mon2scb.put(txn);

        end

        $display("[MONITOR] Monitoring completed");

    endtask : run

endclass : tile_storage_monitor
