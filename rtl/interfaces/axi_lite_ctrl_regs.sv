`timescale 1ns/1ps
import accelerator_pkg::*;

module axi_lite_ctrl_regs(
//system
    input logic clk,
    input logic rst,
//AW (Write Address)
    input logic [AXIL_ADDR_W-1:0] s_axil_awaddr,
    input logic s_axil_awvalid,
    output logic s_axil_awready,
//W (Write Data)
    input logic [AXIL_DATA_W-1:0] s_axil_wdata,
    input logic [AXIL_STRB_W-1:0] s_axil_wstrb,
    input logic s_axil_wvalid,
    output logic s_axil_wready,
//B (Write Response)
    output logic [1:0] s_axil_bresp,
    output logic s_axil_bvalid,
    input logic s_axil_bready,
//AR (Read Address)
    input logic [AXIL_ADDR_W-1:0] s_axil_araddr,
    input logic s_axil_arvalid,
    output logic s_axil_arready,
//R (Read Data)
    output logic [AXIL_DATA_W-1:0] s_axil_rdata,
    output logic [1:0] s_axil_rresp,
    output logic s_axil_rvalid,
    input logic s_axil_rready,
//config going to compute_fsm / datapath
    output logic start_pulse,
    output logic soft_rst_pulse,
    output logic clear_accum,
    output logic is_last_k,
    output logic load_phase,
    output logic bank_sel,
    output logic relu_enable,
    output dim_t valid_m,
    output dim_t valid_n,
    output dim_t valid_k,
    output logic [TILE_ID_W-1:0] a_tile_id,
    output logic [TILE_ID_W-1:0] b_tile_id,
    output logic [C_TILE_ID_W-1:0] c_tile_id,
    output logic [NUM_TILES_W-1:0] num_tiles,
    output logic [15:0] m_dim,
    output logic [15:0] n_dim,
    output logic [15:0] k_dim,
//status coming from compute_fsm
    input compute_state_e fsm_state,
    input err_code_e err_code,
    input logic [31:0] cycle_cnt,
    input logic fsm_idle,
    input logic fsm_busy,
    input logic fsm_done,
    input logic fsm_err
);
//internal_registers
logic aw_seen;
logic w_seen;
logic [AXIL_ADDR_W-1:0] awaddr_reg;
logic [AXIL_DATA_W-1:0] wdata_reg;
logic [AXIL_STRB_W-1:0] wstrb_reg;

logic done_sticky;
logic err_sticky;

//Combinational ready signals
always_comb begin
    s_axil_awready = !aw_seen && !s_axil_bvalid;
    s_axil_wready  = !w_seen  && !s_axil_bvalid;
    s_axil_arready = !s_axil_rvalid;
end

//Write channel
always_ff @(posedge clk) begin
    start_pulse    <= 1'b0;
    soft_rst_pulse <= 1'b0;

    if (rst) begin
        aw_seen       <= 1'b0;
        w_seen        <= 1'b0;
        awaddr_reg    <= '0;
        wdata_reg     <= '0;
        wstrb_reg     <= '0;
        s_axil_bresp  <= AXIL_RESP_OKAY;
        s_axil_bvalid <= 1'b0;

        clear_accum   <= 1'b0;
        is_last_k     <= 1'b0;
        load_phase    <= 1'b0;
        bank_sel      <= 1'b0;
        relu_enable   <= 1'b0;
        valid_m       <= '0;
        valid_n       <= '0;
        valid_k       <= '0;
        a_tile_id     <= '0;
        b_tile_id     <= '0;
        c_tile_id     <= '0;
        num_tiles     <= '0;
        m_dim         <= '0;
        n_dim         <= '0;
        k_dim         <= '0;

        done_sticky   <= 1'b0;
        err_sticky    <= 1'b0;
    end else begin
        //Sticky status latching
        if (fsm_done) done_sticky <= 1'b1;
        if (fsm_err)  err_sticky  <= 1'b1;

        //Latch AW channel independently
        if (s_axil_awvalid && s_axil_awready) begin
            aw_seen    <= 1'b1;
            awaddr_reg <= s_axil_awaddr;
        end

        //Latch W channel independently
        if (s_axil_wvalid && s_axil_wready) begin
            w_seen    <= 1'b1;
            wdata_reg <= s_axil_wdata;
            wstrb_reg <= s_axil_wstrb;
        end

        //Commit register write once both AW and W are received
        if (aw_seen && w_seen && !s_axil_bvalid) begin
            aw_seen       <= 1'b0;
            w_seen        <= 1'b0;
            s_axil_bvalid <= 1'b1;
            s_axil_bresp  <= AXIL_RESP_OKAY;

            case (awaddr_reg[5:2])
                REG_CTRL[5:2]: begin
                    if (wstrb_reg[0]) begin
                        start_pulse    <= wdata_reg[CTRL_START_BIT];
                        soft_rst_pulse <= wdata_reg[CTRL_SOFT_RST_BIT];
                        clear_accum    <= wdata_reg[CTRL_CLEAR_ACCUM_BIT];
                        is_last_k      <= wdata_reg[CTRL_IS_LAST_K_BIT];
                        load_phase     <= wdata_reg[CTRL_LOAD_PHASE_BIT];
                        bank_sel       <= wdata_reg[CTRL_BANK_SEL_BIT];

                        if (wdata_reg[CTRL_START_BIT] || wdata_reg[CTRL_SOFT_RST_BIT]) begin
                            done_sticky <= 1'b0;
                            err_sticky  <= 1'b0;
                        end
                    end
                end

                REG_STATUS[5:2]: begin
                    //W1C for sticky done & err bits
                    if (wstrb_reg[0]) begin
                        if (wdata_reg[STATUS_DONE_BIT]) done_sticky <= 1'b0;
                        if (wdata_reg[STATUS_ERR_BIT])  err_sticky  <= 1'b0;
                    end
                end

                REG_M_DIM[5:2]: begin
                    if (wstrb_reg[0]) m_dim[7:0]  <= wdata_reg[7:0];
                    if (wstrb_reg[1]) m_dim[15:8] <= wdata_reg[15:8];
                end

                REG_N_DIM[5:2]: begin
                    if (wstrb_reg[0]) n_dim[7:0]  <= wdata_reg[7:0];
                    if (wstrb_reg[1]) n_dim[15:8] <= wdata_reg[15:8];
                end

                REG_K_DIM[5:2]: begin
                    if (wstrb_reg[0]) k_dim[7:0]  <= wdata_reg[7:0];
                    if (wstrb_reg[1]) k_dim[15:8] <= wdata_reg[15:8];
                end

                REG_VALID_DIMS[5:2]: begin
                    if (wstrb_reg[0]) begin
                        valid_m <= wdata_reg[2:0];
                        valid_n <= wdata_reg[6:4];
                    end
                    if (wstrb_reg[1]) begin
                        valid_k <= wdata_reg[10:8];
                    end
                end

                REG_TILE_PHASE[5:2]: begin
                    if (wstrb_reg[0]) a_tile_id      <= wdata_reg[7:0];
                    if (wstrb_reg[1]) b_tile_id      <= wdata_reg[15:8];
                    if (wstrb_reg[2]) begin
                        c_tile_id      <= wdata_reg[20:16];
                        num_tiles[2:0] <= wdata_reg[23:21];
                    end
                    if (wstrb_reg[3]) num_tiles[8:3] <= wdata_reg[29:24];
                end

                REG_RELU_CTRL[5:2]: begin
                    if (wstrb_reg[0]) relu_enable <= wdata_reg[RELU_EN_BIT];
                end

                default: begin
                    s_axil_bresp <= AXIL_RESP_SLVERR;
                end
            endcase
        end

        //Complete write response handshake
        if (s_axil_bvalid && s_axil_bready) begin
            s_axil_bvalid <= 1'b0;
        end
    end
end

//Read channel
always_ff @(posedge clk) begin
    if (rst) begin
        s_axil_rdata  <= '0;
        s_axil_rresp  <= AXIL_RESP_OKAY;
        s_axil_rvalid <= 1'b0;
    end else begin
        if (s_axil_arvalid && s_axil_arready) begin
            s_axil_rvalid <= 1'b1;
            s_axil_rresp  <= AXIL_RESP_OKAY;

            case (s_axil_araddr[5:2])
                REG_CTRL[5:2]: begin
                    s_axil_rdata <= {26'd0, bank_sel, load_phase, is_last_k, clear_accum, 2'b00};
                end

                REG_STATUS[5:2]: begin
                    s_axil_rdata <= {25'd0, fsm_state, err_sticky, done_sticky, fsm_busy, fsm_idle};
                end

                REG_M_DIM[5:2]: begin
                    s_axil_rdata <= {16'd0, m_dim};
                end

                REG_N_DIM[5:2]: begin
                    s_axil_rdata <= {16'd0, n_dim};
                end

                REG_K_DIM[5:2]: begin
                    s_axil_rdata <= {16'd0, k_dim};
                end

                REG_VALID_DIMS[5:2]: begin
                    s_axil_rdata <= {21'd0, valid_k, 1'b0, valid_n, 1'b0, valid_m};
                end

                REG_TILE_PHASE[5:2]: begin
                    s_axil_rdata <= {2'd0, num_tiles, c_tile_id, b_tile_id, a_tile_id};
                end

                REG_ERR_CODE[5:2]: begin
                    s_axil_rdata <= {28'd0, err_code};
                end

                REG_CYCLE_CNT[5:2]: begin
                    s_axil_rdata <= cycle_cnt;
                end

                REG_RELU_CTRL[5:2]: begin
                    s_axil_rdata <= {31'd0, relu_enable};
                end

                default: begin
                    s_axil_rdata <= 32'd0;
                    s_axil_rresp <= AXIL_RESP_SLVERR;
                end
            endcase
        end

        if (s_axil_rvalid && s_axil_rready) begin
            s_axil_rvalid <= 1'b0;
        end
    end
end

endmodule : axi_lite_ctrl_regs