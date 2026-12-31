import accelerator_pkg::*;

module tile_loader_skew (
    // clk and rst
    input  logic clk,
    input  logic rst,

    // tile control signals
    input  logic       start_tile,
    input  logic       rd_bank,
    input  logic [7:0] a_tile_id,
    input  logic [7:0] b_tile_id,
    input  dim_t       valid_m,
    input  dim_t       valid_n,
    input  dim_t       valid_k,

    // status signals
    output logic loader_busy,
    output logic wave_done,

    // BRAM
    output logic                            a_rd_en,
    output logic [8:0]                      a_rd_addr,
    input  logic [TILE_M*TILE_N*DATA_W-1:0] a_rd_data,

    output logic                            b_rd_en,
    output logic [8:0]                      b_rd_addr,
    input  logic [TILE_M*TILE_N*DATA_W-1:0] b_rd_data,

    // Array Control Signals
    output logic                            weight_load,
    output logic                            mac_enable,
    output logic [TILE_M*TILE_N*DATA_W-1:0] b_padded_flat,
    output logic [TILE_M*DATA_W-1:0]        act_skew_flat,
    output logic [TILE_M-1:0]               act_valid_out
);

    typedef enum logic [1:0] {ST_IDLE, ST_PRELOAD, ST_WAVE} loader_state_e;
    loader_state_e state;

    logic [127:0]             a_tile_reg;      // holds current A tile for skewing
    logic [3:0]               wave_step;       // tracks current wave step (0..10)

    // Registered next-state signals to break the wave_step -> DSP48E1 critical path
    logic [TILE_M*DATA_W-1:0] act_skew_next;
    logic [TILE_M-1:0]        act_valid_next;
    logic                     mac_enable_next;
    logic                     wave_done_next;

    // FSM and wave counter
    always_ff @(posedge clk) begin
        if (rst) begin
            state      <= ST_IDLE;
            a_tile_reg <= '0;
            wave_step  <= 4'd0;
        end else begin
            case (state)
                ST_IDLE: begin
                    if (start_tile) begin
                        state <= ST_PRELOAD;
                    end
                end

                ST_PRELOAD: begin
                    a_tile_reg <= a_rd_data;
                    wave_step  <= 4'd0;
                    state      <= ST_WAVE;
                end

                ST_WAVE: begin
                    if (wave_step == 4'd10) begin
                        wave_step <= 4'd0;
                        state     <= ST_IDLE;
                    end else begin
                        wave_step <= wave_step + 4'd1;
                    end
                end

                default: begin
                    state <= ST_IDLE;
                end
            endcase
        end
    end

    // BRAM reads, control next-state signals, and B-tile zero-padding
    always_comb begin
        a_rd_en         = (state == ST_IDLE) && start_tile;
        b_rd_en         = (state == ST_IDLE) && start_tile;
        a_rd_addr       = {rd_bank, a_tile_id};
        b_rd_addr       = {rd_bank, b_tile_id};
        weight_load     = (state == ST_PRELOAD);
        mac_enable_next = (state == ST_WAVE);
        loader_busy     = (state != ST_IDLE);
        wave_done_next  = (state == ST_WAVE) && (wave_step == 4'd10);

        for (int k = 0; k < 4; k = k + 1) begin
            for (int c = 0; c < 4; c = c + 1) begin
                if ((k < valid_k) && (c < valid_n)) begin
                    b_padded_flat[((k * 4 + c) * 8) +: 8] = b_rd_data[((k * 4 + c) * 8) +: 8];
                end else begin
                    b_padded_flat[((k * 4 + c) * 8) +: 8] = 8'sd0;
                end
            end
        end
    end

    // Combinational A-tile diagonal skew & zero-padding -> *_next signals only
    always_comb begin
        act_skew_next  = '0;
        act_valid_next = '0;
        if (state == ST_WAVE) begin
            for (int r = 0; r < TILE_M; r = r + 1) begin
                if ((int'(wave_step) >= r) && (int'(wave_step) < (r + TILE_M))) begin
                    act_valid_next[r] = 1'b1; // Always propagate valid beat so c_valid_out[3] completes
                    if ((dim_t'(int'(wave_step) - r) < valid_m) && (dim_t'(r) < valid_k)) begin
                        act_skew_next[(r * DATA_W) +: DATA_W] =
                            a_tile_reg[(((int'(wave_step) - r) * TILE_K + r) * DATA_W) +: DATA_W];
                    end else begin
                        act_skew_next[(r * DATA_W) +: DATA_W] = 8'sd0;
                    end
                end
            end
        end
    end

    // 1-cycle output register stage (aligned together for systolic array)
    always_ff @(posedge clk) begin
        if (rst) begin
            act_skew_flat <= '0;
            act_valid_out <= '0;
            mac_enable    <= 1'b0;
            wave_done     <= 1'b0;
        end else begin
            act_skew_flat <= act_skew_next;
            act_valid_out <= act_valid_next;
            mac_enable    <= mac_enable_next;
            wave_done     <= wave_done_next;
        end
    end

endmodule : tile_loader_skew
