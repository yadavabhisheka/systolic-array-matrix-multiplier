
class tile_storage_test;

    // Environment Handle
    tile_storage_environment env;

    // Virtual Interfaces
    virtual tile_storage_if.DRIVER drv_vif;
    virtual tile_storage_if.MONITOR mon_vif;


    // Constructor
    function new(
        virtual tile_storage_if.DRIVER drv_vif,
        virtual tile_storage_if.MONITOR mon_vif
    );

        this.drv_vif = drv_vif;
        this.mon_vif = mon_vif;

        // Create Environment
        env = new(drv_vif, mon_vif);

    endfunction : new


    // Test Run
    task run();

        $display("");
        $display("______________________________________");
        $display("          TILE STORAGE TEST           ");
        $display("______________________________________");

        // Execute Generator regression suite
        // Generator runs TC1 to TC14 exactly once.
        env.run();

        // Wait for Scoreboard to process stop command
        #1;

        // Display final Scoreboard report
        env.report();

        $display("");
        $display("[TEST] All test sequences completed");
        $display("[TEST] Test execution finished");

    endtask : run

endclass : tile_storage_test
