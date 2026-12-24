`timescale 1ns/1ps
`ifndef COMPUTE_IF_SV
`define COMPUTE_IF_SV
interface compute_if(input logic clk);
import accelerator_pkg::*;
//system
    logic rst;
//bram write port
    logic wr_en;
    buf_target_e wr_target;
    logic [8:0] wr_addr;
    logic [TILE_M*TILE_K*DATA_W-1:0] wr_data;
//control_&_TILE_IDs
    logic start_tile;
    logic rd_bank;
    logic [7:0] a_tile_id;
    logic [7:0] b_tile_id;
    logic [4:0] c_tile_id;

//flags
    logic clear_accum;
    logic is_last_k;
    logic relu_enable;
//dimensions    
    dim_t valid_m;
    dim_t valid_n;
    dim_t valid_k;
//status
    logic busy;
    logic ST_DONE;
//host_readout
    logic host_c_rd_en;
    logic [8:0]host_c_rd_addr;
    acc_t host_c_rd_data;

clocking drv_cb @(posedge clk);
    default input #1step output #1ns;
    output rst,wr_en,wr_target,wr_data,wr_addr,start_tile,rd_bank,a_tile_id,b_tile_id,
            c_tile_id,clear_accum,is_last_k,relu_enable,valid_m,valid_n,valid_k,
            host_c_rd_en,host_c_rd_addr;
    input busy,ST_DONE,host_c_rd_data;    
endclocking

clocking mon_cb @(posedge clk);
    default input #1step ;
    input rst,wr_en,wr_target,wr_data,wr_addr,start_tile,rd_bank,a_tile_id,b_tile_id,
            c_tile_id,clear_accum,is_last_k,relu_enable,valid_m,valid_n,valid_k,
            host_c_rd_en,host_c_rd_addr,busy,ST_DONE,host_c_rd_data;    
endclocking
modport DRV (
input clk,
clocking drv_cb
);
modport MON (
input clk,
clocking mon_cb
);
modport DUT (
input clk,rst,wr_en,wr_target,wr_addr,wr_data,start_tile,rd_bank,a_tile_id,b_tile_id,c_tile_id,
        clear_accum,is_last_k,relu_enable,valid_m,valid_n,valid_k,host_c_rd_en,host_c_rd_addr,
output busy,ST_DONE,host_c_rd_data
);

property no_start_tile_when_busy;
    @(posedge clk)disable iff(rst)
        busy |-> !start_tile;
endproperty

p_no_start_tile_when_busy: assert property(no_start_tile_when_busy)
        else $error("start_tile pulsed while busy!");
endinterface
`endif