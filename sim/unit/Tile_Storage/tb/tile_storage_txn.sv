import accelerator_pkg::*;

class tile_storage_txn;

    // A/B COMMON WRITE
    rand bit wr_en;
    rand buf_target_e wr_target;
    rand bit [8:0] wr_addr;
    rand bit [TILE_M*TILE_K*DATA_W-1:0] wr_data;

    // A CACHE READ
    rand bit a_rd_en;
    rand bit [8:0] a_rd_addr;

    // B CACHE READ
    rand bit b_rd_en;
    rand bit [8:0] b_rd_addr;

    // C CACHE WRITE
    rand bit c_wr_en;
    rand bit [8:0] c_wr_addr;
    rand acc_t c_wr_data;

    // C CACHE READ
    rand bit c_rd_en;
    rand bit [8:0] c_rd_addr;

    // DUT OUTPUT DATA (MONITOR)
    logic [TILE_M*TILE_K*DATA_W-1:0] a_rd_data;
    logic [TILE_M*TILE_K*DATA_W-1:0] b_rd_data;
    acc_t c_rd_data;

    bit stop;

 
// DISPLAY TRANSACTION


function void display();

    $display("______________ TILE STORAGE TRANSACTION _____________");

    $display("A/B COMMON WRITE");
    $display("wr_en     = %0b", wr_en);
    $display("wr_target = %0d", wr_target);
    $display("wr_addr   = %0d", wr_addr);
    $display("wr_data   = %h", wr_data);

    $display("A CACHE READ");
    $display("a_rd_en   = %0b", a_rd_en);
    $display("a_rd_addr = %0d", a_rd_addr);

    $display("B CACHE READ");
    $display("b_rd_en   = %0b", b_rd_en);
    $display("b_rd_addr = %0d", b_rd_addr);

    $display("C CACHE WRITE");
    $display("c_wr_en   = %0b", c_wr_en);
    $display("c_wr_addr = %0d", c_wr_addr);
    $display("c_wr_data = %0d", c_wr_data);

    $display("C CACHE READ");
    $display("c_rd_en   = %0b", c_rd_en);
    $display("c_rd_addr = %0d", c_rd_addr);

    $display("____________________________________________________");

endfunction : display


endclass : tile_storage_txn