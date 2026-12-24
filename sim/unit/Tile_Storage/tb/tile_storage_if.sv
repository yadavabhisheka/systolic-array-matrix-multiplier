interface tile_storage_if(input logic clk);

    import accelerator_pkg::*;
    
    // A/B COMMON WRITE
    logic wr_en;
    buf_target_e wr_target;
    logic [8:0] wr_addr;
    logic [TILE_M*TILE_K*DATA_W-1:0] wr_data;

    //A CACHE READ INTERFACE
    logic a_rd_en;
    logic [8:0] a_rd_addr;
    logic [TILE_M*TILE_K*DATA_W-1:0] a_rd_data;

    // B CACHE READ INTERFACE
    logic b_rd_en;
    logic [8:0] b_rd_addr;
    logic [TILE_M*TILE_K*DATA_W-1:0] b_rd_data;

    // C CACHE WRITE INTERFACE
    logic c_wr_en;
    logic [8:0] c_wr_addr;
    acc_t c_wr_data;    

    // C CACHE READ INTERFACE
    logic c_rd_en;
    logic [8:0] c_rd_addr;
    acc_t c_rd_data;

    // Driver Clocking Block

    clocking drv_cb @(negedge clk);

    default input #1step output #0;

    output wr_en;
    output wr_target;
    output wr_addr;
    output wr_data;

    output a_rd_en;
    output a_rd_addr;

    output b_rd_en;
    output b_rd_addr;

    output c_wr_en;
    output c_wr_addr;
    output c_wr_data;

    output c_rd_en;
    output c_rd_addr;

    endclocking

    // Monitor Clocking Block
    clocking mon_cb @(negedge clk);

    default input #1step;

    input wr_en;
    input wr_target;
    input wr_addr;
    input wr_data;

    input a_rd_en;
    input a_rd_addr;
    input a_rd_data;

    input b_rd_en;
    input b_rd_addr;
    input b_rd_data;

    input c_wr_en;
    input c_wr_addr;
    input c_wr_data;

    input c_rd_en;
    input c_rd_addr;
    input c_rd_data;

    endclocking

    // Modports

    // DUT signal directions
    modport DUT (
        input clk,

        input wr_en,
        input wr_target,
        input wr_addr,
        input wr_data,

        input a_rd_en,
        input a_rd_addr,
        output a_rd_data,

        input b_rd_en,
        input b_rd_addr,
        output b_rd_data,

        input c_wr_en,
        input c_wr_addr,
        input c_wr_data,

        input c_rd_en,
        input c_rd_addr,
        output c_rd_data
    );


    // Driver accesses only drv_cb
    modport DRIVER (
        clocking drv_cb
    );


    // Monitor accesses only mon_cb
    modport MONITOR (
        clocking mon_cb
    );



endinterface : tile_storage_if