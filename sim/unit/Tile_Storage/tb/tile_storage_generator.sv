
import accelerator_pkg::*;

class tile_storage_generator;

    // Generator to Driver Mailbox
    mailbox #(tile_storage_txn) gen2drv;

    // Transaction Handle
    tile_storage_txn txn;

    // Number of random transactions
    int num_transactions;


    // Constructor
    function new(
        mailbox #(tile_storage_txn) gen2drv,
        int num_transactions = 100
    );

        this.gen2drv = gen2drv;
        this.num_transactions = num_transactions;

    endfunction : new


    // -----------------------------------------
    // COMMON TASK TO SEND TRANSACTION
    // -----------------------------------------
    task send_txn(tile_storage_txn t);

        gen2drv.put(t);

    endtask : send_txn


    // =========================================
    // DIRECTED TEST CASES
    // =========================================

    // TC1: WRITE ADDRESS ZERO
    task TC1_WRITE_ADDRESS_ZERO();

        $display("\n[TC1] WRITE ADDRESS ZERO");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 0;
        txn.wr_data = 128'h123456789ABCDEF00112233445566778;

        send_txn(txn);

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 0;

        send_txn(txn);

    endtask


    // TC2: WRITE ADDRESS 511
    task TC2_WRITE_ADDRESS_511();

        $display("\n[TC2] WRITE ADDRESS 511");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_B;
        txn.wr_addr = 511;
        txn.wr_data = 128'hFEDCBA98765432100123456789ABCDEF;

        send_txn(txn);

        txn = new();
        txn.b_rd_en = 1;
        txn.b_rd_addr = 511;

        send_txn(txn);

    endtask


    // TC3: WRITE SAME ADDRESS TWICE
    task TC3_WRITE_SAME_ADDRESS_TWICE();

        $display("\n[TC3] WRITE SAME ADDRESS TWICE");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 10;
        txn.wr_data = 128'h11111111111111111111111111111111;

        send_txn(txn);

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 10;
        txn.wr_data = 128'hAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA;

        send_txn(txn);

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 10;

        send_txn(txn);

    endtask


    // TC4: BACK-TO-BACK A WRITES
    task TC4_BACK_TO_BACK_A_WRITES();

        $display("\n[TC4] BACK-TO-BACK A WRITES");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 20;
        txn.wr_data = 128'h11112222333344445555666677778888;

        send_txn(txn);

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 21;
        txn.wr_data = 128'hAAAABBBBCCCCDDDDEEEEFFFF00001111;

        send_txn(txn);

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 20;

        send_txn(txn);

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 21;

        send_txn(txn);

    endtask


    // TC5: BACK-TO-BACK B WRITES
    task TC5_BACK_TO_BACK_B_WRITES();

        $display("\n[TC5] BACK-TO-BACK B WRITES");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_B;
        txn.wr_addr = 30;
        txn.wr_data = 128'h123456789ABCDEF0123456789ABCDEF0;

        send_txn(txn);

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_B;
        txn.wr_addr = 31;
        txn.wr_data = 128'hFEDCBA9876543210FEDCBA9876543210;

        send_txn(txn);

        txn = new();
        txn.b_rd_en = 1;
        txn.b_rd_addr = 30;

        send_txn(txn);

        txn = new();
        txn.b_rd_en = 1;
        txn.b_rd_addr = 31;

        send_txn(txn);

    endtask


    // TC6: READ IMMEDIATELY AFTER WRITE
    task TC6_READ_AFTER_WRITE();

        $display("\n[TC6] READ IMMEDIATELY AFTER WRITE");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 40;
        txn.wr_data = 128'hCAFEBABE123456789ABCDEF012345678;

        send_txn(txn);

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 40;

        send_txn(txn);

    endtask


    // TC7: READ ENABLE ZERO
    task TC7_READ_ENABLE_ZERO();

        $display("\n[TC7] READ ENABLE ZERO");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 50;
        txn.wr_data = 128'h123456789ABCDEF0123456789ABCDEF0;

        send_txn(txn);

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 50;

        send_txn(txn);

        // Read disabled; output must hold previous value
        txn = new();
        txn.a_rd_en = 0;
        txn.a_rd_addr = 51;

        send_txn(txn);

    endtask


    // TC8: SIMULTANEOUS A AND B READS
    task TC8_SIMULTANEOUS_A_B_READS();

        $display("\n[TC8] SIMULTANEOUS A AND B READS");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 60;
        txn.wr_data = 128'h11112222333344445555666677778888;

        send_txn(txn);

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_B;
        txn.wr_addr = 60;
        txn.wr_data = 128'hAAAABBBBCCCCDDDDEEEEFFFF00001111;

        send_txn(txn);

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 60;
        txn.b_rd_en = 1;
        txn.b_rd_addr = 60;

        send_txn(txn);

    endtask


    // TC9: SIMULTANEOUS WRITE AND READ
    task TC9_SIMULTANEOUS_WRITE_AND_READ();

        $display("\n[TC9] SIMULTANEOUS WRITE AND READ");

        // Preload B memory
        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_B;
        txn.wr_addr = 70;
        txn.wr_data = 128'h55556666777788889999AAAABBBBCCCC;

        send_txn(txn);

        // Write A while reading A and B
        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 70;
        txn.wr_data = 128'h123456789ABCDEF0123456789ABCDEF0;

        txn.a_rd_en = 1;
        txn.a_rd_addr = 60;

        txn.b_rd_en = 1;
        txn.b_rd_addr = 70;

        send_txn(txn);

        // Read newly written A location
        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 70;

        send_txn(txn);

    endtask


    // TC10: C READ AND WRITE TOGETHER
    task TC10_C_READ_WRITE_TOGETHER();

        $display("\n[TC10] C READ AND WRITE TOGETHER");

        // Initial C write
        txn = new();
        txn.c_wr_en = 1;
        txn.c_wr_addr = 80;
        txn.c_wr_data = 32'sd100;

        send_txn(txn);

        // Read and write same address together
        txn = new();
        txn.c_wr_en = 1;
        txn.c_wr_addr = 80;
        txn.c_wr_data = 32'sd200;

        txn.c_rd_en = 1;
        txn.c_rd_addr = 80;

        send_txn(txn);

        // Read updated value
        txn = new();
        txn.c_rd_en = 1;
        txn.c_rd_addr = 80;

        send_txn(txn);

    endtask


    // TC11: READ AND WRITE DIFFERENT ADDRESSES
    task TC11_DIFFERENT_ADDRESS_READ_WRITE();

        $display("\n[TC11] READ AND WRITE DIFFERENT ADDRESSES");

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 90;
        txn.wr_data = 128'h123456789ABCDEF0123456789ABCDEF0;

        send_txn(txn);

        txn = new();
        txn.wr_en = 1;
        txn.wr_target = TARGET_A;
        txn.wr_addr = 91;
        txn.wr_data = 128'hAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA;

        txn.a_rd_en = 1;
        txn.a_rd_addr = 90;

        send_txn(txn);

    endtask


    // TC12: NEGATIVE AND MAXIMUM INT32 C DATA
    task TC12_SIGNED_C_DATA();

        $display("\n[TC12] SIGNED C DATA");

        // Minimum signed INT32
        txn = new();
        txn.c_wr_en = 1;
        txn.c_wr_addr = 100;
        txn.c_wr_data = 32'sh80000000;

        send_txn(txn);

        txn = new();
        txn.c_rd_en = 1;
        txn.c_rd_addr = 100;

        send_txn(txn);

        // Maximum signed INT32
        txn = new();
        txn.c_wr_en = 1;
        txn.c_wr_addr = 101;
        txn.c_wr_data = 32'sh7FFFFFFF;

        send_txn(txn);

        txn = new();
        txn.c_rd_en = 1;
        txn.c_rd_addr = 101;

        send_txn(txn);

    endtask


    // TC14: READ FROM UNWRITTEN ADDRESS
    task TC14_READ_UNWRITTEN_ADDRESS();

        $display("\n[TC14] READ FROM UNWRITTEN ADDRESS");

        txn = new();
        txn.a_rd_en = 1;
        txn.a_rd_addr = 500;

        send_txn(txn);

        txn = new();
        txn.b_rd_en = 1;
        txn.b_rd_addr = 500;

        send_txn(txn);

        txn = new();
        txn.c_rd_en = 1;
        txn.c_rd_addr = 500;

        send_txn(txn);

    endtask


    // =========================================
    // RANDOM TESTING
    // =========================================

    // TC13: RANDOM ADDRESSES AND DATA
    task TC13_RANDOM_ADDRESSES_AND_DATA();

        $display("\n[TC13] RANDOM ADDRESSES AND DATA");

        repeat (num_transactions) begin

            txn = new();

            if (!txn.randomize()) begin
                $error("[GENERATOR] Randomization failed");
                return;
            end

            send_txn(txn);

        end

        $display("[TC13] Random testing completed");

    endtask


    // =========================================
    // GENERATOR RUN TASK
    // =========================================

    task run();

        $display("\n______________________________________");
        $display("       GENERATOR STARTED              ");
        $display("______________________________________");

        // Directed Test Cases
        TC1_WRITE_ADDRESS_ZERO();
        TC2_WRITE_ADDRESS_511();
        TC3_WRITE_SAME_ADDRESS_TWICE();
        TC4_BACK_TO_BACK_A_WRITES();
        TC5_BACK_TO_BACK_B_WRITES();
        TC6_READ_AFTER_WRITE();
        TC7_READ_ENABLE_ZERO();
        TC8_SIMULTANEOUS_A_B_READS();
        TC9_SIMULTANEOUS_WRITE_AND_READ();
        TC10_C_READ_WRITE_TOGETHER();
        TC11_DIFFERENT_ADDRESS_READ_WRITE();
        TC12_SIGNED_C_DATA();

        // Random Test
        TC13_RANDOM_ADDRESSES_AND_DATA();

        // Unwritten Address Test
        TC14_READ_UNWRITTEN_ADDRESS();

        // Send Stop Command to Driver
        txn = new();
        txn.stop = 1;
        gen2drv.put(txn);

        $display("\n[GENERATOR] All test cases generated");
        $display("[GENERATOR] Stop command sent to Driver");

    endtask : run

endclass : tile_storage_generator
