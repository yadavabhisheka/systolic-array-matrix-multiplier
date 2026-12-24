
interface tile_loader_if(input logic clk);

    import accelerator_pkg::*;



    logic rst;
    logic start_tile;

    logic rd_bank;
    logic [7:0] a_tile_id;
    logic [7:0] b_tile_id;

    dim_t valid_m;
    dim_t valid_n;
    dim_t valid_k;


    logic loader_busy;
    logic wave_done;


    logic a_rd_en;
    logic [8:0] a_rd_addr;

    logic [TILE_M*TILE_N*DATA_W-1:0] a_rd_data;


    logic b_rd_en;
    logic [8:0] b_rd_addr;

    logic [TILE_M*TILE_N*DATA_W-1:0] b_rd_data;

    logic weight_load;
    logic mac_enable;


    logic [TILE_M*TILE_N*DATA_W-1:0] b_padded_flat;


    logic [TILE_M*DATA_W-1:0] act_skew_flat;
    logic [TILE_M-1:0] act_valid_out;

    clocking drv_cb @(negedge clk);

        default input #1step output #0;

        // Drive DUT inputs
        output rst;
        output start_tile;

        output rd_bank;
        output a_tile_id;
        output b_tile_id;

        output valid_m;
        output valid_n;
        output valid_k;

        // Simulated memory responses
        output a_rd_data;
        output b_rd_data;

        // Observe DUT outputs
        input loader_busy;
        input wave_done;

        input a_rd_en;
        input a_rd_addr;

        input b_rd_en;
        input b_rd_addr;

        input weight_load;
        input mac_enable;

        input b_padded_flat;

        input act_skew_flat;
        input act_valid_out;

    endclocking


    clocking mon_cb @(posedge clk);

        default input #1step;

        input rst;
        input start_tile;

        input rd_bank;
        input a_tile_id;
        input b_tile_id;

        input valid_m;
        input valid_n;
        input valid_k;

        input loader_busy;
        input wave_done;

        input a_rd_en;
        input a_rd_addr;
        input a_rd_data;

        input b_rd_en;
        input b_rd_addr;
        input b_rd_data;

        input weight_load;
        input mac_enable;

        input b_padded_flat;

        input act_skew_flat;
        input act_valid_out;

    endclocking
    // DUT connection
    modport DUT (
        input clk,
        input rst,
        input start_tile,

        input rd_bank,
        input a_tile_id,
        input b_tile_id,

        input valid_m,
        input valid_n,
        input valid_k,

        input a_rd_data,
        input b_rd_data,

        output loader_busy,
        output wave_done,

        output a_rd_en,
        output a_rd_addr,

        output b_rd_en,
        output b_rd_addr,

        output weight_load,
        output mac_enable,

        output b_padded_flat,

        output act_skew_flat,
        output act_valid_out
    );


    // Driver connection
    modport DRIVER (
        clocking drv_cb
    );


    // Monitor connection
    modport MONITOR (
        clocking mon_cb
    );


endinterface : tile_loader_if
