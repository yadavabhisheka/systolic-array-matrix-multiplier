import accelerator_pkg::*;

class tile_loader_env;

    // MAILBOXES
    mailbox #(tile_loader_txn) gen2drv;
    mailbox #(tile_loader_txn) mon2scb;

    // COMPONENTS
    tile_loader_gen        gen;
    tile_loader_driver     driver;
    tile_loader_monitor    monitor;
    tile_loader_scoreboard scoreboard;


    // CONSTRUCTOR
    function new(
        virtual tile_loader_if.DRIVER drv_vif,
        virtual tile_loader_if.MONITOR mon_vif
    );

        // CREATE MAILBOXES
        gen2drv = new();
        mon2scb = new();

        // CREATE COMPONENTS
        gen = new(gen2drv);

        driver = new(
            drv_vif,
            gen2drv
        );

        monitor = new(
            mon_vif,
            mon2scb
        );

        scoreboard = new(mon2scb);

    endfunction


    // ENVIRONMENT TASK
    task run();

        $display("________________________________________________");
        $display("              TILE LOADER ENVIRONMENT           ");
        $display("________________________________________________");

        fork

            gen.run();

            driver.run();

            monitor.run();

            scoreboard.run();

        join_none


        // WAIT FOR DRIVER COMPLETION
        wait(driver.driver_done == 1'b1);


        // STOP MONITOR
        monitor.stop_monitor = 1'b1;


        // WAIT FOR SCOREBOARD COMPLETION
        wait(scoreboard.scoreboard_done == 1'b1);


        $display("________________________________________________");
        $display("          TILE LOADER VERIFICATION DONE         ");
        $display("________________________________________________");

    endtask

endclass : tile_loader_env