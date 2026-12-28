#ifndef ACCEL_RUNNER_H
#define ACCEL_RUNNER_H

#include <stdint.h>

/* Return codes */
#define ACCEL_OK            0
#define ACCEL_ERR_DMA       (-1)
#define ACCEL_ERR_HW        (-2)
#define ACCEL_ERR_TIMEOUT   (-3)
#define ACCEL_ERR_DIMS      (-4)

/* Telemetry collected across one full tiled GEMM call */
typedef struct {
    uint32_t total_tiles;
    uint32_t pl_cycles_sum;
    uint32_t pl_cycles_min;
    uint32_t pl_cycles_max;
    double   e2e_time_us;
    double   cpu_dma_overhead_us;
    uint32_t dma_poll_iters;
    uint32_t err_flags;
    uint64_t ops;
    double   gops;
} AccelStats;

/* Initialize AXI DMA and soft-reset the systolic array accelerator */
int accel_init(void);

/*
 * Run tiled signed INT8 x INT8 -> INT32 GEMM (+ optional ReLU) on the PL.
 *   A: row-major [M x K]
 *   B: row-major [K x N]
 *   C: row-major [M x N] (written in place)
 */
int accel_run_gemm(const int8_t *A,
                   const int8_t *B,
                   int32_t *C,
                   uint32_t M,
                   uint32_t N,
                   uint32_t K,
                   uint8_t relu_en,
                   AccelStats *stats);

#endif /* ACCEL_RUNNER_H */