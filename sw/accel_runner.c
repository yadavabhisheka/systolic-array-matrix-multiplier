#include "accel_runner.h"
#include "accel_regs.h"
#include "dma_driver.h"

#include <string.h>
#include "xil_cache.h"
#include "xiltimer.h"

#define ACCEL_FSM_TIMEOUT   5000000U
#define TILE_IN_BYTES       16U     /* 4x4 INT8 = 16 bytes = 4 x 32-bit beats */
#define TILE_OUT_MAX_BYTES  64U     /* 4x4 INT32 = 64 bytes */

/* 64-byte-aligned DDR3 staging buffers for AXI DMA (cache-line safe) */
static int8_t  tx_b_buf[16] __attribute__((aligned(64)));
static int8_t  tx_a_buf[16] __attribute__((aligned(64)));
static int32_t rx_c_buf[16] __attribute__((aligned(64)));

static void pack_tile_i8(int8_t dst[16],
                         const int8_t *src,
                         uint32_t src_stride,
                         uint32_t row_base,
                         uint32_t col_base,
                         uint32_t valid_rows,
                         uint32_t valid_cols) {
    for (uint32_t r = 0; r < TILE_SZ; r++) {
        for (uint32_t c = 0; c < TILE_SZ; c++) {
            if (r < valid_rows && c < valid_cols) {
                dst[r * TILE_SZ + c] = src[(row_base + r) * src_stride + (col_base + c)];
            } else {
                dst[r * TILE_SZ + c] = 0; /* zero-pad edge lanes */
            }
        }
    }
}

int accel_init(void) {
    int rc = dma_init(DMA_DEFAULT_TIMEOUT);
    if (rc != DMA_OK) {
        return ACCEL_ERR_DMA;
    }

    /* Pulse soft_rst and clear sticky status bits */
    accel_write(REG_CTRL, CTRL_SOFT_RST);
    accel_write(REG_STATUS, STATUS_DONE | STATUS_ERR);
    return ACCEL_OK;
}

int accel_run_gemm(const int8_t *A,
                   const int8_t *B,
                   int32_t *C,
                   uint32_t M,
                   uint32_t N,
                   uint32_t K,
                   uint8_t relu_en,
                   AccelStats *stats) {
    if (!A || !B || !C || M == 0U || N == 0U || K == 0U) {
        return ACCEL_ERR_DIMS;
    }

    AccelStats local_stats;
    memset(&local_stats, 0, sizeof(local_stats));
    local_stats.pl_cycles_min = 0xFFFFFFFFU;

    XTime t_start, t_end;
    XTime_GetTime(&t_start);

    /* Program full matrix dimensions and ReLU enable */
    accel_write(REG_M_DIM, M);
    accel_write(REG_N_DIM, N);
    accel_write(REG_K_DIM, K);
    accel_write(REG_RELU_CTRL, relu_en ? RELU_ENABLE : 0U);

    uint8_t c_tile_id = 0U;

    for (uint32_t im = 0U; im < M; im += TILE_SZ) {
        uint32_t vm = ((M - im) >= TILE_SZ) ? TILE_SZ : (M - im);

        for (uint32_t jn = 0U; jn < N; jn += TILE_SZ) {
            uint32_t vn = ((N - jn) >= TILE_SZ) ? TILE_SZ : (N - jn);

            for (uint32_t ik = 0U; ik < K; ik += TILE_SZ) {
                uint32_t vk = ((K - ik) >= TILE_SZ) ? TILE_SZ : (K - ik);
                uint32_t clear_accum = (ik == 0U) ? 1U : 0U;
                uint32_t is_last_k   = ((ik + TILE_SZ) >= K) ? 1U : 0U;
                uint32_t rx_bytes    = vm * vn * 4U;

                /* 1. Pack B (weights) and A (activations) with edge zero-padding */
                pack_tile_i8(tx_b_buf, B, N, ik, jn, vk, vn);
                pack_tile_i8(tx_a_buf, A, K, im, ik, vm, vk);

                /* 2. Flush D-Cache so DMA reads fresh data from DDR3 */
                Xil_DCacheFlushRange((UINTPTR)tx_b_buf, TILE_IN_BYTES);
                Xil_DCacheFlushRange((UINTPTR)tx_a_buf, TILE_IN_BYTES);

                /* 3. Program tile registers (num_tiles = 1 per chunk) */
                accel_write(REG_VALID_DIMS, PACK_VALID_DIMS(vm, vn, vk));
                accel_write(REG_TILE_PHASE, PACK_TILE_PHASE(0U, 0U, c_tile_id, 1U));
                accel_write(REG_STATUS, STATUS_DONE | STATUS_ERR);

                /* 4. Arm S2MM before starting the accelerator on the last K chunk */
                if (is_last_k) {
                    Xil_DCacheInvalidateRange((UINTPTR)rx_c_buf, TILE_OUT_MAX_BYTES);
                    if (dma_start_s2mm((uintptr_t)rx_c_buf, rx_bytes) != DMA_OK) {
                        local_stats.err_flags |= 0x100U;
                        if (stats) *stats = local_stats;
                        return ACCEL_ERR_DMA;
                    }
                }

                /* 5. Pulse START -> FSM enters ST_LOAD_B */
                uint32_t ctrl = CTRL_START;
                if (clear_accum) ctrl |= CTRL_CLEAR_ACCUM;
                if (is_last_k)   ctrl |= CTRL_IS_LAST_K;
                accel_write(REG_CTRL, ctrl);

                /* 6. Send B tile (16 bytes, TLAST on beat 3) */
                uint32_t sr = 0U;
                if (dma_start_mm2s((uintptr_t)tx_b_buf, TILE_IN_BYTES) != DMA_OK ||
                    dma_wait_mm2s(DMA_DEFAULT_TIMEOUT, &local_stats.dma_poll_iters, &sr) != DMA_OK) {
                    local_stats.err_flags |= (sr ? sr : 0x200U);
                    if (stats) *stats = local_stats;
                    return ACCEL_ERR_DMA;
                }

                /* 7. Send A tile (16 bytes, TLAST on beat 3) -> ST_LOAD_A -> ST_RUN_WAVE */
                sr = 0U;
                if (dma_start_mm2s((uintptr_t)tx_a_buf, TILE_IN_BYTES) != DMA_OK ||
                    dma_wait_mm2s(DMA_DEFAULT_TIMEOUT, &local_stats.dma_poll_iters, &sr) != DMA_OK) {
                    local_stats.err_flags |= (sr ? sr : 0x400U);
                    if (stats) *stats = local_stats;
                    return ACCEL_ERR_DMA;
                }

                /* 8. Wait for FSM done_sticky or err_sticky */
                uint32_t timeout = ACCEL_FSM_TIMEOUT;
                uint32_t sts;
                do {
                    sts = accel_read(REG_STATUS);
                    if (sts & STATUS_ERR) {
                        local_stats.err_flags |= accel_read(REG_ERR_CODE);
                        accel_write(REG_CTRL, CTRL_SOFT_RST);
                        if (stats) *stats = local_stats;
                        return ACCEL_ERR_HW;
                    }
                    if (--timeout == 0U) {
                        local_stats.err_flags |= 0x800U;
                        if (stats) *stats = local_stats;
                        return ACCEL_ERR_TIMEOUT;
                    }
                } while (!(sts & STATUS_DONE));

                /* 9. Record per-tile PL cycle telemetry */
                uint32_t cyc = accel_read(REG_CYCLE_CNT);
                local_stats.total_tiles++;
                local_stats.pl_cycles_sum += cyc;
                if (cyc < local_stats.pl_cycles_min) local_stats.pl_cycles_min = cyc;
                if (cyc > local_stats.pl_cycles_max) local_stats.pl_cycles_max = cyc;
                local_stats.err_flags |= accel_read(REG_ERR_CODE);

                /* 10. Wait for S2MM, invalidate D-Cache, and unpack valid C elements */
                if (is_last_k) {
                    sr = 0U;
                    if (dma_wait_s2mm(DMA_DEFAULT_TIMEOUT, &local_stats.dma_poll_iters, &sr) != DMA_OK) {
                        local_stats.err_flags |= (sr ? sr : 0x1000U);
                        if (stats) *stats = local_stats;
                        return ACCEL_ERR_DMA;
                    }
                    Xil_DCacheInvalidateRange((UINTPTR)rx_c_buf, TILE_OUT_MAX_BYTES);

                    uint32_t idx = 0U;
                    for (uint32_t r = 0U; r < vm; r++) {
                        for (uint32_t c = 0U; c < vn; c++) {
                            C[(im + r) * N + (jn + c)] = rx_c_buf[idx++];
                        }
                    }
                }
            }

            c_tile_id = (uint8_t)((c_tile_id + 1U) & 0x1FU);
        }
    }

    XTime_GetTime(&t_end);

    if (local_stats.total_tiles == 0U) {
        local_stats.pl_cycles_min = 0U;
    }

    double e2e_us = 1000000.0 * (double)(t_end - t_start) / (double)COUNTS_PER_SECOND;
    double pl_us  = (double)local_stats.pl_cycles_sum / PL_CLK_MHZ;
    uint64_t ops  = 2ULL * (uint64_t)M * (uint64_t)N * (uint64_t)K;

    local_stats.e2e_time_us         = e2e_us;
    local_stats.cpu_dma_overhead_us = (e2e_us > pl_us) ? (e2e_us - pl_us) : 0.0;
    local_stats.ops                 = ops;
    local_stats.gops                = (e2e_us > 0.0) ? ((double)ops / (e2e_us * 1e3)) : 0.0;

    if (stats) {
        *stats = local_stats;
    }
    return ACCEL_OK;
}