
import accelerator_pkg::*;

class tile_loader_monitor;

    virtual tile_loader_if.MONITOR vif;

    mailbox #(tile_loader_txn) mon2scb;

    tile_loader_txn txn;

    bit stop_monitor;
    bit monitor_done;


    // CONSTRUCTOR
    function new(
        virtual tile_loader_if.MONITOR vif,
        mailbox #(tile_loader_txn) mon2scb
    );

        this.vif = vif;
        this.mon2scb = mon2scb;

        stop_monitor = 0;
        monitor_done = 0;

    endfunction


    // MONITOR TASK
    task run();

        $display("________________________________________________");
        $display("              TILE LOADER MONITOR               ");
        $display("________________________________________________");

        forever begin

            @(vif.mon_cb);

            if (stop_monitor)
                break;

            txn = new();

            // CONTROL INPUTS
            txn.rst        = vif.mon_cb.rst;
            txn.start_tile = vif.mon_cb.start_tile;

            txn.rd_bank    = vif.mon_cb.rd_bank;
            txn.a_tile_id  = vif.mon_cb.a_tile_id;
            txn.b_tile_id  = vif.mon_cb.b_tile_id;

            txn.valid_m    = vif.mon_cb.valid_m;
            txn.valid_n    = vif.mon_cb.valid_n;
            txn.valid_k    = vif.mon_cb.valid_k;

            // MEMORY DATA
            txn.a_rd_data  = vif.mon_cb.a_rd_data;
            txn.b_rd_data  = vif.mon_cb.b_rd_data;

            // STATUS OUTPUTS
            txn.loader_busy = vif.mon_cb.loader_busy;
            txn.wave_done   = vif.mon_cb.wave_done;

            // MEMORY READ OUTPUTS
            txn.a_rd_en   = vif.mon_cb.a_rd_en;
            txn.a_rd_addr = vif.mon_cb.a_rd_addr;

            txn.b_rd_en   = vif.mon_cb.b_rd_en;
            txn.b_rd_addr = vif.mon_cb.b_rd_addr;

            // COMPUTE CONTROL
            txn.weight_load = vif.mon_cb.weight_load;
            txn.mac_enable  = vif.mon_cb.mac_enable;

            // DATA OUTPUTS
            txn.b_padded_flat = vif.mon_cb.b_padded_flat;

            txn.act_skew_flat = vif.mon_cb.act_skew_flat;
            txn.act_valid_out = vif.mon_cb.act_valid_out;

            // SEND TO SCOREBOARD
            mon2scb.put(txn);

        end

        // SEND END-OF-TEST MARKER
        txn = new();

        txn.end_of_test = 1'b1;

        mon2scb.put(txn);

        monitor_done = 1'b1;

        $display("Monitor completed");

    endtask

endclass : tile_loader_monitor
