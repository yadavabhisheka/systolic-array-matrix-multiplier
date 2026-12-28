`timescale 1ns/1ps
import accelerator_pkg::*;

module compute_fsm(
//system
    input logic clk,
    input logic rst,
//config from axi_lite_ctrl_regs
    input logic start_pulse,
    input logic soft_rst_pulse,
    input logic is_last_k,
    input dim_t valid_m,
    input dim_t valid_n,
    input dim_t valid_k,
    input logic [NUM_TILES_W-1:0] num_tiles,
//axis_input_adapter handshake
    output logic load_en,
    output buf_target_e load_target,
    input logic in_load_done,
    input err_code_e in_err_code,
//compute_storage_top handshake
    output logic start_tile,
    input logic compute_done,
//axis_output_packer handshake
    output logic drain_en,
    input logic out_drain_done,
//status to axi_lite_ctrl_regs
    output logic fsm_idle,
    output logic fsm_busy,
    output logic fsm_done,
    output logic fsm_err,
    output compute_state_e fsm_state,
    output err_code_e err_code,
    output logic [31:0] cycle_cnt
);

compute_state_e state;
logic dims_valid;

//Dimension sanity check: valid_m/n/k in [1..4] and num_tiles != 0
always_comb begin
    dims_valid = (valid_m >= 3'd1) && (valid_m <= 3'd4) &&
                 (valid_n >= 3'd1) && (valid_n <= 3'd4) &&
                 (valid_k >= 3'd1) && (valid_k <= 3'd4) &&
                 (num_tiles != '0);

    //Default outputs
    load_en     = 1'b0;
    load_target = TARGET_B;
    drain_en    = 1'b0;
    fsm_idle    = 1'b0;
    fsm_busy    = 1'b0;
    fsm_err     = 1'b0;
    fsm_state   = state;

    case (state)
        ST_IDLE: begin
            fsm_idle = 1'b1;
        end

        ST_LOAD_B: begin
            load_en     = 1'b1;
            load_target = TARGET_B;
            fsm_busy    = 1'b1;
        end

        ST_LOAD_A: begin
            load_en     = 1'b1;
            load_target = TARGET_A;
            fsm_busy    = 1'b1;
        end

        ST_PRELOAD_B: begin
            //Handled internally by tile_loader_skew; kept for enum completeness
            fsm_busy = 1'b1;
        end

        ST_RUN_WAVE: begin
            fsm_busy = 1'b1;
        end

        ST_DRAIN_C: begin
            drain_en = !out_drain_done;
            fsm_busy = 1'b1;
        end

        ST_DONE: begin
            fsm_idle = 1'b0;
        end

        ST_ERROR: begin
            fsm_err = 1'b1;
        end

        default: begin
            fsm_err = 1'b1;
        end
    endcase
end

//Sequential FSM transitions, 1-cycle pulses, error latch, and cycle counter
always_ff @(posedge clk) begin
    start_tile <= 1'b0;
    fsm_done   <= 1'b0;

    if (rst || soft_rst_pulse) begin
        state      <= ST_IDLE;
        err_code   <= ERR_NONE;
        cycle_cnt  <= 32'd0;
    end else begin
        //Increment cycle counter while actively processing
        if (fsm_busy) begin
            cycle_cnt <= cycle_cnt + 32'd1;
        end

        case (state)
            ST_IDLE: begin
                if (start_pulse) begin
                    if (!dims_valid) begin
                        err_code <= ERR_INVALID_DIMS;
                        state    <= ST_ERROR;
                    end else begin
                        err_code  <= ERR_NONE;
                        cycle_cnt <= 32'd0;
                        state     <= ST_LOAD_B;
                    end
                end
            end

            ST_LOAD_B: begin
                if (in_err_code != ERR_NONE) begin
                    err_code <= in_err_code;
                    state    <= ST_ERROR;
                end else if (in_load_done) begin
                    state <= ST_LOAD_A;
                end
            end

            ST_LOAD_A: begin
                if (in_err_code != ERR_NONE) begin
                    err_code <= in_err_code;
                    state    <= ST_ERROR;
                end else if (in_load_done) begin
                    start_tile <= 1'b1;
                    state      <= ST_RUN_WAVE;
                end
            end

            ST_PRELOAD_B: begin
                state <= ST_RUN_WAVE;
            end

            ST_RUN_WAVE: begin
                if (compute_done) begin
                    if (is_last_k) begin
                        state <= ST_DRAIN_C;
                    end else begin
                        state <= ST_DONE;
                    end
                end
            end

            ST_DRAIN_C: begin
                if (out_drain_done) begin
                    state <= ST_DONE;
                end
            end

            ST_DONE: begin
                fsm_done <= 1'b1;
                state    <= ST_IDLE;
            end

            ST_ERROR: begin
                //Hold error state and err_code until rst or soft_rst_pulse
                state <= ST_ERROR;
            end

            default: begin
                err_code <= ERR_NONE;
                state    <= ST_IDLE;
            end
        endcase
    end
end

endmodule : compute_fsm