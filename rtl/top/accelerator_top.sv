`timescale 1ns/1ps
import accelerator_pkg::*;
module accelerator_top(
//system
    input logic aclk,
    input logic aresetn,
//S_AXI_LITE
    input logic [5:0] s_axil_awaddr,
    input logic s_axil_awvalid,
    output logic s_axil_awready,
    input logic [31:0] s_axil_wdata,
    input logic [3:0] s_axil_wstrb,
    input logic s_axil_wvalid,
    output logic s_axil_wready,
    output logic [1:0] s_axil_bresp,
    output logic s_axil_bvalid,
    input logic s_axil_bready,
    input logic [5:0] s_axil_araddr,
    input logic s_axil_arvalid,
    output logic s_axil_arready,
    output logic [31:0] s_axil_rdata,
    output logic [1:0] s_axil_rresp,
    output logic s_axil_rvalid,
    input logic s_axil_rready,
//S_AXIS
    input logic [31:0] s_axis_tdata,
    input logic s_axis_tvalid,
    output logic s_axis_tready,
    input logic s_axis_tlast,
//M_AXIS
    output logic [31:0] m_axis_tdata,
    output logic m_axis_tvalid,
    input logic m_axis_tready,
    output logic m_axis_tlast
);
//reset
logic rst;
logic core_rst;

//config wires
logic start_pulse;
logic soft_rst_pulse;
logic clear_accum;
logic is_last_k;
logic load_phase;
logic bank_sel;
logic relu_enable;
dim_t valid_m;
dim_t valid_n;
dim_t valid_k;
logic [TILE_ID_W-1:0] a_tile_id;
logic [TILE_ID_W-1:0] b_tile_id;
logic [C_TILE_ID_W-1:0] c_tile_id;
logic [NUM_TILES_W-1:0] num_tiles;
logic [15:0] m_dim;
logic [15:0] n_dim;
logic [15:0] k_dim;

//status wires
compute_state_e fsm_state;
err_code_e err_code;
logic [31:0] cycle_cnt;
logic fsm_idle;
logic fsm_busy;
logic fsm_done;
logic fsm_err;

//adapter & compute wires
logic load_en;
buf_target_e load_target;
logic in_load_done;
err_code_e in_err_code;
logic wr_en;
buf_target_e wr_target;
logic [BRAM_ADDR_W-1:0] wr_addr;
logic [TILE_M*TILE_K*DATA_W-1:0] wr_data;
logic start_tile;
logic compute_busy;
logic compute_done;
logic drain_en;
logic out_drain_done;
logic host_c_rd_en;
logic [BRAM_ADDR_W-1:0] host_c_rd_addr;
acc_t host_c_rd_data;

assign rst = ~aresetn;
assign core_rst = rst || soft_rst_pulse;

axi_lite_ctrl_regs u_axi_lite_ctrl_regs(
    .clk(aclk),
    .rst(rst),
    .s_axil_awaddr(s_axil_awaddr),
    .s_axil_awvalid(s_axil_awvalid),
    .s_axil_awready(s_axil_awready),
    .s_axil_wdata(s_axil_wdata),
    .s_axil_wstrb(s_axil_wstrb),
    .s_axil_wvalid(s_axil_wvalid),
    .s_axil_wready(s_axil_wready),
    .s_axil_bresp(s_axil_bresp),
    .s_axil_bvalid(s_axil_bvalid),
    .s_axil_bready(s_axil_bready),
    .s_axil_araddr(s_axil_araddr),
    .s_axil_arvalid(s_axil_arvalid),
    .s_axil_arready(s_axil_arready),
    .s_axil_rdata(s_axil_rdata),
    .s_axil_rresp(s_axil_rresp),
    .s_axil_rvalid(s_axil_rvalid),
    .s_axil_rready(s_axil_rready),
    .start_pulse(start_pulse),
    .soft_rst_pulse(soft_rst_pulse),
    .clear_accum(clear_accum),
    .is_last_k(is_last_k),
    .load_phase(load_phase),
    .bank_sel(bank_sel),
    .relu_enable(relu_enable),
    .valid_m(valid_m),
    .valid_n(valid_n),
    .valid_k(valid_k),
    .a_tile_id(a_tile_id),
    .b_tile_id(b_tile_id),
    .c_tile_id(c_tile_id),
    .num_tiles(num_tiles),
    .m_dim(m_dim),
    .n_dim(n_dim),
    .k_dim(k_dim),
    .fsm_state(fsm_state),
    .err_code(err_code),
    .cycle_cnt(cycle_cnt),
    .fsm_idle(fsm_idle),
    .fsm_busy(fsm_busy),
    .fsm_done(fsm_done),
    .fsm_err(fsm_err)
);

compute_fsm u_compute_fsm(
    .clk(aclk),
    .rst(rst),
    .start_pulse(start_pulse),
    .soft_rst_pulse(soft_rst_pulse),
    .is_last_k(is_last_k),
    .valid_m(valid_m),
    .valid_n(valid_n),
    .valid_k(valid_k),
    .num_tiles(num_tiles),
    .load_en(load_en),
    .load_target(load_target),
    .in_load_done(in_load_done),
    .in_err_code(in_err_code),
    .start_tile(start_tile),
    .compute_done(compute_done),
    .drain_en(drain_en),
    .out_drain_done(out_drain_done),
    .fsm_idle(fsm_idle),
    .fsm_busy(fsm_busy),
    .fsm_done(fsm_done),
    .fsm_err(fsm_err),
    .fsm_state(fsm_state),
    .err_code(err_code),
    .cycle_cnt(cycle_cnt)
);

axis_input_adapter u_axis_input_adapter(
    .clk(aclk),
    .rst(core_rst),
    .load_en(load_en),
    .load_target(load_target),
    .wr_bank(bank_sel),
    .num_tiles(num_tiles),
    .s_axis_tdata(s_axis_tdata),
    .s_axis_tvalid(s_axis_tvalid),
    .s_axis_tready(s_axis_tready),
    .s_axis_tlast(s_axis_tlast),
    .wr_en(wr_en),
    .wr_target(wr_target),
    .wr_addr(wr_addr),
    .wr_data(wr_data),
    .load_done(in_load_done),
    .err_code(in_err_code),
    .base_tile_id((load_target == TARGET_A) ? a_tile_id : b_tile_id)
);

compute_storage_top u_compute_storage_top(
    .clk(aclk),
    .rst(core_rst),
    .wr_en(wr_en),
    .wr_target(wr_target),
    .wr_addr(wr_addr),
    .wr_data(wr_data),
    .start_tile(start_tile),
    .rd_bank(bank_sel),
    .a_tile_id(a_tile_id),
    .b_tile_id(b_tile_id),
    .c_tile_id(c_tile_id),
    .clear_accum(clear_accum),
    .is_last_k(is_last_k),
    .relu_enable(relu_enable),
    .valid_m(valid_m),
    .valid_n(valid_n),
    .valid_k(valid_k),
    .busy(compute_busy),
    .ST_DONE(compute_done),
    .host_c_rd_en(host_c_rd_en),
    .host_c_rd_addr(host_c_rd_addr),
    .host_c_rd_data(host_c_rd_data)
);

axis_output_packer u_axis_output_packer(
    .clk(aclk),
    .rst(core_rst),
    .drain_en(drain_en),
    .c_tile_id(c_tile_id),
    .valid_m(valid_m),
    .valid_n(valid_n),
    .host_c_rd_en(host_c_rd_en),
    .host_c_rd_addr(host_c_rd_addr),
    .host_c_rd_data(host_c_rd_data),
    .m_axis_tdata(m_axis_tdata),
    .m_axis_tvalid(m_axis_tvalid),
    .m_axis_tready(m_axis_tready),
    .m_axis_tlast(m_axis_tlast),
    .drain_done(out_drain_done)
);

endmodule:accelerator_top