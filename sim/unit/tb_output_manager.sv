
`timescale 1ns/1ps
import accelerator_pkg::*;

// Interface connecting the testbench and DUT
interface om_if(input logic clk);
logic rst;
logic tile_start;
logic [4:0] c_tile_id;
logic clear_accum;
logic is_last_k;
logic relu_enable;
dim_t valid_m;
dim_t valid_n;
logic accum_busy;
logic accum_done;
logic [TILE_N*ACC_W-1:0] c_out_flat;
logic [TILE_N-1:0] c_valid_out;
logic c_rd_en;
logic [8:0] c_rd_addr;
acc_t c_rd_data;
logic c_wr_en;
logic [8:0] c_wr_addr;
acc_t c_wr_data;

// Drive inputs at negedge and sample outputs safely
clocking cb @(negedge clk);
default input #1step output #0;
output rst,tile_start,c_tile_id,clear_accum,is_last_k;
output relu_enable,valid_m,valid_n,c_out_flat,c_valid_out;
input accum_busy,accum_done,c_rd_en,c_rd_addr;
input c_wr_en,c_wr_addr,c_wr_data;
endclocking
endinterface

module tb_output_manager;

logic clk;
om_if intf(clk);

acc_t memory [0:511];
acc_t C_mat [0:TILE_M-1][0:TILE_N-1];
acc_t stimulus [0:TILE_M-1][0:TILE_N-1];

integer pass_count=0;
integer fail_count=0;
integer i,j;
integer address;

// Clock generation
initial begin
clk=0;
forever #5 clk=~clk;
end

// DUT instance
output_manager dut(
.clk(clk),
.rst(intf.rst),
.tile_start(intf.tile_start),
.c_tile_id(intf.c_tile_id),
.clear_accum(intf.clear_accum),
.is_last_k(intf.is_last_k),
.relu_enable(intf.relu_enable),
.valid_m(intf.valid_m),
.valid_n(intf.valid_n),
.accum_busy(intf.accum_busy),
.accum_done(intf.accum_done),
.c_out_flat(intf.c_out_flat),
.c_valid_out(intf.c_valid_out),
.c_rd_en(intf.c_rd_en),
.c_rd_addr(intf.c_rd_addr),
.c_rd_data(intf.c_rd_data),
.c_wr_en(intf.c_wr_en),
.c_wr_addr(intf.c_wr_addr),
.c_wr_data(intf.c_wr_data)
);

// Simple external C-memory model
assign intf.c_rd_data=memory[intf.c_rd_addr];

always @(posedge clk) begin
if(intf.c_wr_en)
memory[intf.c_wr_addr] <= intf.c_wr_data;
end

// Convert tile coordinates into memory address
function automatic integer get_address(input logic [4:0] id,input integer r,input integer c);
get_address={id,r[1:0],c[1:0]};
endfunction

// Initialize memory
task initialize_memory;
begin
for(integer k=0;k<512;k=k+1)
memory[k]='0;
end
endtask

// Reset task
task reset_dut;
begin
@(intf.cb);
intf.cb.rst<=1;
intf.cb.tile_start<=0;
intf.cb.clear_accum<=0;
intf.cb.is_last_k<=0;
intf.cb.relu_enable<=0;
intf.cb.valid_m<=4;
intf.cb.valid_n<=4;
intf.cb.c_out_flat<='0;
intf.cb.c_valid_out<='0;
repeat(2) @(intf.cb);
intf.cb.rst<=0;
@(intf.cb);
end
endtask

// Create a matrix of input partial sums
task create_stimulus(input integer seed);
begin
for(integer r=0;r<TILE_M;r=r+1)
for(integer c=0;c<TILE_N;c=c+1)
stimulus[r][c]=acc_t'(seed+r*10+c);
end
endtask

// Start one output tile transaction
task start_tile(
input logic [4:0] tile_id,
input logic clr,
input logic relu,
input logic last_k,
input dim_t vm,
input dim_t vn
);
begin
@(intf.cb);
intf.cb.c_tile_id<=tile_id;
intf.cb.clear_accum<=clr;
intf.cb.relu_enable<=relu;
intf.cb.is_last_k<=last_k;
intf.cb.valid_m<=vm;
intf.cb.valid_n<=vn;
intf.cb.tile_start<=1;
@(intf.cb);
intf.cb.tile_start<=0;
end
endtask

// Send skewed column beats from T4 to T10
task send_skewed_beats;
acc_t value;
integer row_index;
begin
for(integer t=0;t<7;t=t+1)begin
@(intf.cb);
intf.cb.c_valid_out<='0;
intf.cb.c_out_flat<='0;

for(integer c=0;c<TILE_N;c=c+1)begin
if((t>=c)&&(t<c+TILE_M))begin
row_index=t-c;
intf.cb.c_valid_out[c]<=1;
value=stimulus[row_index][c];
intf.cb.c_out_flat[c*ACC_W+:ACC_W]<=value;
end
end
end

@(intf.cb);
intf.cb.c_valid_out<='0;
intf.cb.c_out_flat<='0;
end
endtask

// Wait until the final memory write is reached
task wait_for_done;
begin
do begin
@(intf.cb);
end while(intf.cb.accum_done!==1'b1);

// Allow final write and state transition to complete
@(intf.cb);
end
endtask

// Update golden matrix
task update_golden(
input logic [4:0] tile_id,
input logic clr,
input logic relu,
input logic last_k,
input dim_t vm,
input dim_t vn
);
acc_t expected;
begin
for(integer r=0;r<TILE_M;r=r+1)begin
for(integer c=0;c<TILE_N;c=c+1)begin

address=get_address(tile_id,r,c);

if(clr)
expected=stimulus[r][c];
else
expected=C_mat[r][c]+stimulus[r][c];

// ReLU is applied only on the final K iteration
if(relu&&last_k&&expected[ACC_W-1])
expected='0;

// Edge masking
if((r>=vm)||(c>=vn))
expected='0;

C_mat[r][c]=expected;
end
end
end
endtask

// Compare golden matrix with external memory
task check_matrix(input logic [4:0] tile_id);
begin
for(integer r=0;r<TILE_M;r=r+1)begin
for(integer c=0;c<TILE_N;c=c+1)begin
address=get_address(tile_id,r,c);

if(memory[address]===C_mat[r][c])begin
pass_count=pass_count+1;
$display("PASS: C[%0d][%0d] Expected=%0d Actual=%0d",
r,c,C_mat[r][c],memory[address]);
end
else begin
fail_count=fail_count+1;
$display("FAIL: C[%0d][%0d] Expected=%0d Actual=%0d",
r,c,C_mat[r][c],memory[address]);
end
end
end
end
endtask

// Run one complete output-manager transaction
task run_transaction(
input logic [4:0] tile_id,
input logic clr,
input logic relu,
input logic last_k,
input dim_t vm,
input dim_t vn,
input integer seed
);
begin
create_stimulus(seed);
update_golden(tile_id,clr,relu,last_k,vm,vn);
start_tile(tile_id,clr,relu,last_k,vm,vn);
send_skewed_beats();
wait_for_done();
check_matrix(tile_id);
end
endtask

// Main test sequence
initial begin
$display("--------------------------------------");
$display("OUTPUT MANAGER TESTBENCH STARTED");
$display("--------------------------------------");

initialize_memory();
reset_dut();

// OM_TC01: Reset and idle check
$display("\nOM_TC01: RESET AND IDLE");

if((intf.accum_busy==0)&&(intf.accum_done==0))begin
pass_count++;
$display("PASS: Output manager is idle after reset");
end
else begin
fail_count++;
$display("FAIL: Output manager is not idle");
end

// OM_TC02: Skewed column beat capture T4-T10
$display("\nOM_TC02: SKEWED COLUMN BEAT CAPTURE");
for(i=0;i<TILE_M;i=i+1)
for(j=0;j<TILE_N;j=j+1)
C_mat[i][j]='0;

run_transaction(5'd1,1'b1,1'b0,1'b1,dim_t'(4),dim_t'(4),100);

// OM_TC03: First K accumulation
$display("\nOM_TC03: FIRST K ACCUMULATION");
run_transaction(5'd2,1'b1,1'b0,1'b0,dim_t'(4),dim_t'(4),10);

// OM_TC04: Subsequent K accumulation
$display("\nOM_TC04: MULTI-K READ MODIFY WRITE");
run_transaction(5'd2,1'b0,1'b0,1'b0,dim_t'(4),dim_t'(4),20);

// OM_TC05: ReLU enabled but not last K
$display("\nOM_TC05: RELU NOT LAST K");
run_transaction(5'd3,1'b1,1'b1,1'b0,dim_t'(4),dim_t'(4),-50);

// OM_TC06: ReLU enabled on last K
$display("\nOM_TC06: RELU ON LAST K");
run_transaction(5'd4,1'b1,1'b1,1'b1,dim_t'(4),dim_t'(4),-50);

// OM_TC07: Edge masking
$display("\nOM_TC07: EDGE MASKING");
run_transaction(5'd5,1'b1,1'b0,1'b1,dim_t'(2),dim_t'(3),30);

// Final summary
$display("\n--------------------------------------");
$display("OUTPUT MANAGER TEST SUMMARY");
$display("--------------------------------------");
$display("TOTAL PASSED CHECKS = %0d",pass_count);
$display("TOTAL FAILED CHECKS = %0d",fail_count);

if(fail_count==0)
$display("FINAL RESULT: ALL TESTS PASSED");
else
$display("FINAL RESULT: TESTS FAILED");

$display("--------------------------------------");
$finish;
end

endmodule
