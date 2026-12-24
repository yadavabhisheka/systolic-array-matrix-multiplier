
import accelerator_pkg::*;

class tile_loader_test;

    // ENVIRONMENT HANDLE
    tile_loader_env env;


    // CONSTRUCTOR
    function new(
        virtual tile_loader_if.DRIVER drv_vif,
        virtual tile_loader_if.MONITOR mon_vif
    );

        env = new(
            drv_vif,
            mon_vif
        );

    endfunction


    // TEST TASK
    task run();

        $display("________________________________________________");
        $display("                TILE LOADER TEST                ");
        $display("________________________________________________");

        env.run();

    endtask

endclass : tile_loader_test
