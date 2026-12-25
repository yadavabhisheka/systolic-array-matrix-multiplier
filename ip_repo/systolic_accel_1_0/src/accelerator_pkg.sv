`timescale 1ns/1ps
package accelerator_pkg;
// 1. Physical Array & Tile Constansts

localparam int ARRAY_SIZE =  4;
localparam int TILE_M = 4;
localparam int TILE_N = 4;
localparam int TILE_K = 4;
localparam int NUM_PES = TILE_M*TILE_N; //16 processing elements

// 2. Bit-Width Constants

localparam int DATA_W = 8;
localparam int PROD_W = 16;
localparam int ACC_W = 32;
localparam int DIM_W = 3;
localparam int AXIS_W = 32;
    
// 3. Timing & Wavefornt Constants

localparam int LOAD_BEATS = 4;
localparam int PRELOAD_CYCLES = 1;
localparam int SKEW_CYCLES = 7;
localparam int WAVE_CYCLES = 11;
localparam int COL_EXIT_BASE = 4;

// 4. Strongly Typed Signed Operands

typedef logic signed[DATA_W-1:0] data_t;
typedef logic signed[PROD_W-1:0] prod_t;
typedef logic signed[ACC_W-1:0] acc_t;
typedef logic unsigned[DIM_W-1:0] dim_t;

// 5. ENUMERATIONS

typedef enum logic {TARGET_B = 1'b0, TARGET_A = 1'b1} buf_target_e;
typedef enum logic [2:0]{ST_IDLE, ST_LOAD_B, ST_LOAD_A, ST_PRELOAD_B, ST_RUN_WAVE, 
                        ST_DRAIN_C, ST_DONE, ST_ERROR} compute_state_e;
typedef enum logic [3:0] {ERR_NONE, ERR_INVALID_DIMS, ERR_TLAST_EARLY, ERR_TLAST_LATE} err_code_e;

// 6. AXI4-Lite Register Offsets 
localparam logic[7:0]REG_CTRL = 8'h00;
localparam logic[7:0]REG_STATUS = 8'h04;
localparam logic[7:0]REG_M_DIM = 8'h08; 
localparam logic[7:0]REG_N_DIM = 8'h0C;
localparam logic[7:0]REG_K_DIM = 8'h10;
localparam logic[7:0]REG_VALID_DIMS = 8'h14;
localparam logic[7:0]REG_TILE_PHASE = 8'h18;
localparam logic[7:0]REG_ERR_CODE = 8'h1C;
localparam logic[7:0]REG_CYCLE_CNT = 8'h20;
localparam logic[7:0]REG_RELU_CTRL = 8'h24;

//7. AXI4-Lite Bus Constants
localparam int AXIL_ADDR_W = 6;
localparam int AXIL_DATA_W = 32;
localparam int AXIL_STRB_W = AXIL_DATA_W/8;
localparam logic [1:0]AXIL_RESP_OKAY = 2'b00;
localparam logic [1:0]AXIL_RESP_SLVERR = 2'b10 ;

//8. Address & Tile-Ined Width Constants
localparam int BRAM_ADDR_W = 9;
localparam int TILE_ID_W = 8;
localparam int C_TILE_ID_W = 5;
localparam int NUM_TILES_W = 9;

//9. REG_CTRL(0x00)Bit-Position Constants
localparam int CTRL_START_BIT = 0;
localparam int CTRL_SOFT_RST_BIT = 1;
localparam int CTRL_CLEAR_ACCUM_BIT = 2;
localparam int CTRL_IS_LAST_K_BIT = 3;
localparam int CTRL_LOAD_PHASE_BIT = 4;
localparam int CTRL_BANK_SEL_BIT = 5;

//10. REG_STATUS (0x04) & REG_RELU_CTRL (0x24)Bit-Position Constants
localparam int STATUS_IDLE_BIT = 0;
localparam int STATUS_BUSY_BIT = 1;
localparam int STATUS_DONE_BIT = 2;
localparam int STATUS_ERR_BIT = 3;
localparam int RELU_EN_BIT = 0;

endpackage : accelerator_pkg
