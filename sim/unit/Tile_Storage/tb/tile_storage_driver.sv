
import accelerator_pkg::*;

class tile_storage_driver;

    // Virtual Interface
    virtual tile_storage_if.DRIVER vif;

    // Generator to Driver Mailbox
    mailbox #(tile_storage_txn) gen2drv;

    // Transaction Handle
    tile_storage_txn txn;


    // Constructor
    function new(
        virtual tile_storage_if.DRIVER vif,
        mailbox #(tile_storage_txn) gen2drv
    );

        this.vif = vif;
        this.gen2drv = gen2drv;

    endfunction : new


    // Driver Run Task
    task run();

        $display("[DRIVER] Starting");

        // Initialize DUT input signals
        @(vif.drv_cb);

        vif.drv_cb.wr_en     <= 0;
        vif.drv_cb.wr_target <= TARGET_A;
        vif.drv_cb.wr_addr   <= 0;
        vif.drv_cb.wr_data   <= 0;

        vif.drv_cb.a_rd_en   <= 0;
        vif.drv_cb.a_rd_addr <= 0;

        vif.drv_cb.b_rd_en   <= 0;
        vif.drv_cb.b_rd_addr <= 0;

        vif.drv_cb.c_wr_en   <= 0;
        vif.drv_cb.c_wr_addr <= 0;
        vif.drv_cb.c_wr_data <= 0;

        vif.drv_cb.c_rd_en   <= 0;
        vif.drv_cb.c_rd_addr <= 0;


        // Receive and drive transactions
        forever begin

            gen2drv.get(txn);

            // Check stop command
            if (txn.stop) begin
                $display("[DRIVER] Received stop command");
                break;
            end

            // Wait for next Driver clocking event
            @(vif.drv_cb);

            // A/B COMMON WRITE
            vif.drv_cb.wr_en     <= txn.wr_en;
            vif.drv_cb.wr_target <= txn.wr_target;
            vif.drv_cb.wr_addr   <= txn.wr_addr;
            vif.drv_cb.wr_data   <= txn.wr_data;

            // A CACHE READ
            vif.drv_cb.a_rd_en   <= txn.a_rd_en;
            vif.drv_cb.a_rd_addr <= txn.a_rd_addr;

            // B CACHE READ
            vif.drv_cb.b_rd_en   <= txn.b_rd_en;
            vif.drv_cb.b_rd_addr <= txn.b_rd_addr;

            // C CACHE WRITE
            vif.drv_cb.c_wr_en   <= txn.c_wr_en;
            vif.drv_cb.c_wr_addr <= txn.c_wr_addr;
            vif.drv_cb.c_wr_data <= txn.c_wr_data;

            // C CACHE READ
            vif.drv_cb.c_rd_en   <= txn.c_rd_en;
            vif.drv_cb.c_rd_addr <= txn.c_rd_addr;

        end

        $display("[DRIVER] Driving completed");

    endtask : run

endclass : tile_storage_driver
