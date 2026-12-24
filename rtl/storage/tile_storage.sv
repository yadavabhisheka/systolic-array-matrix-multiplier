import accelerator_pkg::*;
module tile_storage(
input logic clk,
input logic wr_en,
input buf_target_e wr_target,
input logic [8:0] wr_addr,
input logic [TILE_M*TILE_K*DATA_W-1:0]wr_data,

input logic a_rd_en,
input logic [8:0]a_rd_addr,
output logic [TILE_M*TILE_K*DATA_W-1:0]a_rd_data,

input logic b_rd_en,
input logic [8:0]b_rd_addr,
output logic [TILE_M*TILE_K*DATA_W-1:0]b_rd_data,

input logic c_wr_en,
input logic [8:0]c_wr_addr,
input acc_t c_wr_data,


input logic c_rd_en,
input logic [8:0]c_rd_addr,
output acc_t c_rd_data

);

(*ram_style = "block"*)
logic [TILE_M*TILE_K*DATA_W-1:0]a_cache[0:511];// 512 entries of TILE_M*TILE_K*DATA_W bits each

(*ram_style = "block"*)
logic [TILE_M*TILE_K*DATA_W-1:0]b_cache[0:511];// 512 entries of TILE_M*TILE_K*DATA_W bits each

(*ram_style = "block"*)
acc_t c_cache[0:511];// 512 entries of acc_t bits each

always_ff @( posedge clk ) begin : sync_write
    if(wr_en && (wr_target == TARGET_A)) a_cache[wr_addr] <= wr_data;//write data to A cache when wr_en is asserted and wr_target is TARGET_A
    
    if(wr_en && (wr_target == TARGET_B)) b_cache[wr_addr] <= wr_data;//write data to B cache when wr_en is asserted and wr_target is TARGET_B

    
    if(c_wr_en) c_cache[c_wr_addr] <= c_wr_data;//write data to C cache when c_wr_en is asserted
end

always_ff @( posedge clk ) begin : sync_read
    if(a_rd_en) a_rd_data <= a_cache[a_rd_addr];//write data from A cache when a_rd_en is asserted
    if(b_rd_en) b_rd_data <= b_cache[b_rd_addr];//write data from B cache when b_rd_en is asserted
    if(c_rd_en) c_rd_data <= c_cache[c_rd_addr];//write data from C cache when c_rd_en is asserted
end
endmodule:tile_storage
