
import accelerator_pkg::*;

class tile_loader_txn;

    // CONTROL INPUTS
    rand bit rst;
    rand bit start_tile;
    rand bit rd_bank;

    rand bit [7:0] a_tile_id;
    rand bit [7:0] b_tile_id;

    rand dim_t valid_m;
    rand dim_t valid_n;
    rand dim_t valid_k;

    // MEMORY RESPONSE DATA
    rand bit [TILE_M*TILE_N*DATA_W-1:0] a_rd_data;
    rand bit [TILE_M*TILE_N*DATA_W-1:0] b_rd_data;

    // STATUS OUTPUTS
    bit loader_busy;
    bit wave_done;

    // MEMORY READ OUTPUTS
    bit a_rd_en;
    bit [8:0] a_rd_addr;

    bit b_rd_en;
    bit [8:0] b_rd_addr;

    // COMPUTE CONTROL OUTPUTS
    bit weight_load;
    bit mac_enable;

    // DATA OUTPUTS
    bit [TILE_M*TILE_N*DATA_W-1:0] b_padded_flat;
    bit [TILE_M*DATA_W-1:0] act_skew_flat;
    bit [TILE_M-1:0] act_valid_out;
    
    bit end_of_test;


    // DISPLAY TRANSACTION
    function void display();

        $display("________________________________________");
        $display("          TILE LOADER TRANSACTION       ");
        $display("________________________________________");

        $display("rst          = %0b", rst);
        $display("start_tile   = %0b", start_tile);
        $display("rd_bank      = %0b", rd_bank);

        $display("a_tile_id    = %0d", a_tile_id);
        $display("b_tile_id    = %0d", b_tile_id);

        $display("valid_m      = %0d", valid_m);
        $display("valid_n      = %0d", valid_n);
        $display("valid_k      = %0d", valid_k);

        $display("loader_busy  = %0b", loader_busy);
        $display("wave_done    = %0b", wave_done);

        $display("a_rd_en      = %0b", a_rd_en);
        $display("a_rd_addr    = %0h", a_rd_addr);

        $display("b_rd_en      = %0b", b_rd_en);
        $display("b_rd_addr    = %0h", b_rd_addr);

        $display("weight_load  = %0b", weight_load);
        $display("mac_enable   = %0b", mac_enable);

        $display("act_valid    = %b", act_valid_out);

        $display("____________________________________");

    endfunction

endclass : tile_loader_txn
