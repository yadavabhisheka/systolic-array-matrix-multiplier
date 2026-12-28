#include <stdint.h>
#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include "accel_regs.h"
#include "accel_runner.h"

#define MAX_M 19U
#define MAX_N 27U
#define MAX_K 16U

static int8_t  mat_A[MAX_M * MAX_K];
static int8_t  mat_B[MAX_K * MAX_N];
static int32_t mat_C[MAX_M * MAX_N];

static void print_matrix_i32(const int32_t *C, uint32_t M, uint32_t N) {
    for (uint32_t r = 0U; r < M; r++) {
        xil_printf("  [");
        for (uint32_t c = 0U; c < N; c++) {
            xil_printf("%ld%s", (long)C[r * N + c], (c + 1U < N) ? ", " : "");
        }
        xil_printf("]\r\n");
    }
}

static void print_stats(const char *label, const AccelStats *s) {
    uint32_t e2e_i  = (uint32_t)s->e2e_time_us;
    uint32_t e2e_f  = (uint32_t)((s->e2e_time_us - (double)e2e_i) * 100.0);
    uint32_t ovh_i  = (uint32_t)s->cpu_dma_overhead_us;
    uint32_t ovh_f  = (uint32_t)((s->cpu_dma_overhead_us - (double)ovh_i) * 100.0);
    uint32_t gops_i = (uint32_t)s->gops;
    uint32_t gops_f = (uint32_t)((s->gops - (double)gops_i) * 10000.0);

    xil_printf("--- %s STATS ---\r\n", label);
    xil_printf("  total_tiles         : %lu\r\n", (unsigned long)s->total_tiles);
    xil_printf("  pl_cycles_sum       : %lu (min=%lu, max=%lu)\r\n",
               (unsigned long)s->pl_cycles_sum,
               (unsigned long)s->pl_cycles_min,
               (unsigned long)s->pl_cycles_max);
    xil_printf("  e2e_time_us         : %lu.%02lu us\r\n",
               (unsigned long)e2e_i, (unsigned long)e2e_f);
    xil_printf("  cpu_dma_overhead_us : %lu.%02lu us\r\n",
               (unsigned long)ovh_i, (unsigned long)ovh_f);
    xil_printf("  dma_poll_iters      : %lu\r\n", (unsigned long)s->dma_poll_iters);
    xil_printf("  err_flags           : 0x%08lx\r\n", (unsigned long)s->err_flags);
    xil_printf("  ops                 : %lu\r\n", (unsigned long)s->ops);
    xil_printf("  eff_gops            : %lu.%04lu GOPS\r\n\r\n",
               (unsigned long)gops_i, (unsigned long)gops_f);
}

static void run_case(const char *name,
                     uint32_t M, uint32_t N, uint32_t K,
                     uint8_t relu_en) {
    AccelStats stats;
    int rc = accel_run_gemm(mat_A, mat_B, mat_C, M, N, K, relu_en, &stats);
    xil_printf("========================================\r\n");
    xil_printf("%s (%lux%lux%lu, ReLU=%u) -> rc=%d\r\n",
               name, (unsigned long)M, (unsigned long)N, (unsigned long)K,
               (unsigned int)relu_en, rc);
    if (rc == ACCEL_OK) {
        print_matrix_i32(mat_C, M, N);
    }
    print_stats(name, &stats);
}

int main(void) {
    init_platform();

    xil_printf("\r\n========================================\r\n");
    xil_printf(" Systolic Array Bare-Metal Driver\r\n");
    xil_printf(" PL_CLK: %lu MHz | ACCEL: 0x%08lx | DMA: 0x%08lx\r\n",
               (unsigned long)(PL_CLK_HZ / 1000000U),
               (unsigned long)ACCEL_BASE_ADDR,
               (unsigned long)DMA_BASE_ADDR);
    xil_printf("========================================\r\n\r\n");

    if (accel_init() != ACCEL_OK) {
        xil_printf("[FATAL] accel_init() failed. Check bitstream / DMA SG mode.\r\n");
        cleanup_platform();
        return -1;
    }

    /* Case 1: 4x4 Identity (A x I4, ReLU=0) */
    for (uint32_t r = 0; r < 4; r++) {
        for (uint32_t c = 0; c < 4; c++) {
            mat_A[r * 4 + c] = (int8_t)((int)(r * 4 + c) - 8);
            mat_B[r * 4 + c] = (r == c) ? 1 : 0;
        }
    }
    run_case("CASE 1: 4x4 Identity", 4, 4, 4, 0);

    /* Case 2 & 3: 4x4 Signed Extremes (ReLU=0 and ReLU=1) */
    for (uint32_t r = 0; r < 4; r++) {
        for (uint32_t c = 0; c < 4; c++) {
            mat_A[r * 4 + c] = ((r + c) & 1U) ? -128 : 127;
            mat_B[r * 4 + c] = (r == c) ? -128 : 127;
        }
    }
    run_case("CASE 2: 4x4 Signed Extremes (ReLU=0)", 4, 4, 4, 0);
    run_case("CASE 3: 4x4 Signed Extremes (ReLU=1)", 4, 4, 4, 1);

    /* Case 4: 16x16x16 Multi-K Tiled */
    for (uint32_t r = 0; r < 16; r++) {
        for (uint32_t k = 0; k < 16; k++) {
            mat_A[r * 16 + k] = (int8_t)(((int)(r * 3 - k * 5)) % 16);
        }
    }
    for (uint32_t k = 0; k < 16; k++) {
        for (uint32_t c = 0; c < 16; c++) {
            mat_B[k * 16 + c] = (int8_t)(((int)(c * 7 - k * 2)) % 16);
        }
    }
    run_case("CASE 4: 16x16x16 Multi-K Tiled", 16, 16, 16, 0);

    /* Case 5: 19x27x13 Irregular Edge Tile */
    for (uint32_t r = 0; r < 19; r++) {
        for (uint32_t k = 0; k < 13; k++) {
            mat_A[r * 13 + k] = (int8_t)(((int)(r + k * 2)) % 11 - 5);
        }
    }
    for (uint32_t k = 0; k < 13; k++) {
        for (uint32_t c = 0; c < 27; c++) {
            mat_B[k * 27 + c] = (int8_t)(((int)(c * 3 - k)) % 9 - 4);
        }
    }
    run_case("CASE 5: 19x27x13 Irregular Edge Tile", 19, 27, 13, 0);

    xil_printf("[DONE] All cases complete.\r\n");
    cleanup_platform();
    return 0;
}