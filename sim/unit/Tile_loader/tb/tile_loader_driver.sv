
import accelerator_pkg::*;

class tile_loader_driver;

    virtual tile_loader_if.DRIVER vif;

    mailbox #(tile_loader_txn) gen2drv;

    tile_loader_txn txn;

    bit driver_done;


    // CONSTRUCTOR
    function new(
        virtual tile_loader_if.DRIVER vif,
        mailbox #(tile_loader_txn) gen2drv
    );

        this.vif = vif;
        this.gen2drv = gen2drv;

        driver_done = 0;

    endfunction


    // DRIVER TASK
    task run();

        $display("________________________________________________");
        $display("              TILE LOADER DRIVER                ");
        $display("________________________________________________");

        forever begin

            gen2drv.get(txn);

            // END OF TEST
            if (txn.end_of_test) begin

                driver_done = 1'b1;
                break;

            end


            // RESET TRANSACTION
            if (txn.rst) begin

                @(vif.drv_cb);

                vif.drv_cb.rst        <= 1'b1;
                vif.drv_cb.start_tile <= 1'b0;

                @(vif.drv_cb);

                vif.drv_cb.rst <= 1'b0;

            end

            // NORMAL TRANSACTION
            else begin

                @(vif.drv_cb);

                vif.drv_cb.rst        <= 1'b0;
                vif.drv_cb.start_tile <= txn.start_tile;

                vif.drv_cb.rd_bank   <= txn.rd_bank;
                vif.drv_cb.a_tile_id <= txn.a_tile_id;
                vif.drv_cb.b_tile_id <= txn.b_tile_id;

                vif.drv_cb.valid_m <= txn.valid_m;
                vif.drv_cb.valid_n <= txn.valid_n;
                vif.drv_cb.valid_k <= txn.valid_k;

                vif.drv_cb.a_rd_data <= txn.a_rd_data;
                vif.drv_cb.b_rd_data <= txn.b_rd_data;

                @(vif.drv_cb);

                vif.drv_cb.start_tile <= 1'b0;

                do begin

                    @(vif.drv_cb);

                end while (vif.drv_cb.wave_done !== 1'b1);

                @(vif.drv_cb);

            end

        end

        $display("Driver completed");

    endtask

endclass : tile_loader_driver
