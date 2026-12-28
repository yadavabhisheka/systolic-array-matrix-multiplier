#ifndef ACCEL_REGS_H
#define ACCEL_REGS_H

#include <stdint.h>
#include "xil_io.h"
#include "xparameters.h"

/* ============================================================================
 * Base Addresses (SDT flow — verify against xparameters.h if changed in Vivado)
 * ========================================================================== */
#ifdef XPAR_SYSTOLIC_ACCEL_0_BASEADDR
#define ACCEL_BASE_ADDR     ((uint32_t)XPAR_SYSTOLIC_ACCEL_0_BASEADDR)
#else
#define ACCEL_BASE_ADDR     0x40000000U
#endif

#ifdef XPAR_AXI_DMA_0_BASEADDR
#define DMA_BASE_ADDR       ((uint32_t)XPAR_AXI_DMA_0_BASEADDR)
#else
#define DMA_BASE_ADDR       0x40400000U
#endif

/* ============================================================================
 * Accelerator AXI4-Lite Register Offsets (matches accelerator_pkg.sv)
 * ========================================================================== */
#define REG_CTRL            0x00U   /* R/W: [0]start [1]soft_rst [2]clear_accum [3]is_last_k [4]load_phase [5]bank_sel */
#define REG_STATUS          0x04U   /* RO/W1C: [0]idle [1]busy [2]done(W1C) [3]error(W1C) [6:4]fsm_state */
#define REG_M_DIM           0x08U   /* R/W: full matrix M dimension */
#define REG_N_DIM           0x0CU   /* R/W: full matrix N dimension */
#define REG_K_DIM           0x10U   /* R/W: full matrix K dimension */
#define REG_VALID_DIMS      0x14U   /* R/W: [2:0]valid_m [6:4]valid_n [10:8]valid_k */
#define REG_TILE_PHASE      0x18U   /* R/W: [7:0]a_tile_id [15:8]b_tile_id [20:16]c_tile_id [29:21]num_tiles */
#define REG_ERR_CODE        0x1CU   /* RO: latched error code */
#define REG_CYCLE_CNT       0x20U   /* RO: PL clock cycles while busy */
#define REG_RELU_CTRL       0x24U   /* R/W: [0]relu_enable */

/* REG_CTRL bit masks */
#define CTRL_START          (1U << 0)
#define CTRL_SOFT_RST       (1U << 1)
#define CTRL_CLEAR_ACCUM    (1U << 2)
#define CTRL_IS_LAST_K      (1U << 3)
#define CTRL_LOAD_PHASE_A   (1U << 4)   /* 0 = B (weights), 1 = A (activations) */
#define CTRL_BANK_SEL       (1U << 5)

/* REG_STATUS bit masks */
#define STATUS_IDLE         (1U << 0)
#define STATUS_BUSY         (1U << 1)
#define STATUS_DONE         (1U << 2)   /* sticky, W1C */
#define STATUS_ERR          (1U << 3)   /* sticky, W1C */
#define STATUS_STATE_SHIFT  4U
#define STATUS_STATE_MASK   (0x7U << STATUS_STATE_SHIFT)

/* REG_VALID_DIMS helpers */
#define PACK_VALID_DIMS(vm, vn, vk) \
    (((uint32_t)(vm) & 0x7U) | \
     (((uint32_t)(vn) & 0x7U) << 4) | \
     (((uint32_t)(vk) & 0x7U) << 8))

/* REG_TILE_PHASE helpers */
#define PACK_TILE_PHASE(a_id, b_id, c_id, n_tiles) \
    (((uint32_t)(a_id) & 0xFFU) | \
     (((uint32_t)(b_id) & 0xFFU) << 8) | \
     (((uint32_t)(c_id) & 0x1FU) << 16) | \
     (((uint32_t)(n_tiles) & 0x1FFU) << 21))

/* REG_RELU_CTRL bit masks */
#define RELU_ENABLE         (1U << 0)

/* ============================================================================
 * AXI DMA Direct Register Mode Offsets (PG021)
 * ========================================================================== */
#define DMA_MM2S_DMACR      0x00U
#define DMA_MM2S_DMASR      0x04U
#define DMA_MM2S_SA         0x18U
#define DMA_MM2S_LENGTH     0x28U

#define DMA_S2MM_DMACR      0x30U
#define DMA_S2MM_DMASR      0x34U
#define DMA_S2MM_DA         0x48U
#define DMA_S2MM_LENGTH     0x58U

/* DMACR bits */
#define DMA_CR_RS           (1U << 0)   /* Run / Stop */
#define DMA_CR_RESET        (1U << 2)   /* Soft reset (resets both channels) */

/* DMASR bits */
#define DMA_SR_HALTED       (1U << 0)
#define DMA_SR_IDLE         (1U << 1)
#define DMA_SR_SG_INCLD     (1U << 3)
#define DMA_SR_INT_ERR      (1U << 4)
#define DMA_SR_SLV_ERR      (1U << 5)
#define DMA_SR_DEC_ERR      (1U << 6)
#define DMA_SR_ERR_MASK     (DMA_SR_INT_ERR | DMA_SR_SLV_ERR | DMA_SR_DEC_ERR)
#define DMA_SR_IOC_IRQ      (1U << 12)  /* W1C interrupt-on-complete flag */
#define DMA_SR_IRQ_ALL_W1C  (0x7000U)   /* IOC | Dly | Err W1C bits */

/* 14-bit buffer length register limit: max 16,383 bytes */
#define DMA_MAX_LEN_BYTES   0x3FFFU

/* Hardware constants */
#define PL_CLK_HZ           100000000U
#define PL_CLK_MHZ          100.0
#define TILE_SZ             4U

/* ============================================================================
 * Inline Register Access Helpers
 * ========================================================================== */
static inline void accel_write(uint32_t offset, uint32_t val) {
    Xil_Out32(ACCEL_BASE_ADDR + offset, val);
}

static inline uint32_t accel_read(uint32_t offset) {
    return Xil_In32(ACCEL_BASE_ADDR + offset);
}

static inline void dma_write(uint32_t offset, uint32_t val) {
    Xil_Out32(DMA_BASE_ADDR + offset, val);
}

static inline uint32_t dma_read(uint32_t offset) {
    return Xil_In32(DMA_BASE_ADDR + offset);
}

#endif /* ACCEL_REGS_H */