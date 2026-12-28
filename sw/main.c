#include <stdint.h>
#include "platform.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "accel_regs.h"
#include "accel_runner.h"

#define MAX_M 19U
#define MAX_N 27U
#define MAX_K 16U

#define UART1_SR_ADDR  0xE000102CU
#define UART_SR_TEMPTY 0x08U

/* Shared input staging buffers */
static int8_t  mat_A[MAX_M * MAX_K];
static int8_t  mat_B[MAX_K * MAX_N];

/* Separate persistent output buffers so XSDB can inspect all 5 cases after _exit() */
static int32_t mat_C_id[16];          /* Case 1: 4x4 Identity */
static int32_t mat_C_ext_off[16];     /* Case 2: 4x4 Signed Extremes (ReLU=0) */
static int32_t mat_C_ext_on[16];      /* Case 3: 4x4 Signed Extremes (ReLU=1) */
static int32_t mat_C_16x16[16 * 16];  /* Case 4: 16x16x16 Multi-K Tiled */
static int32_t mat_C_19x27[19 * 27];  /* Case 5: 19x27x13 Irregular Edge Tile */

/* Persistent telemetry array for all 5 cases */
static AccelStats stats_all[5];

static void uart_flush(void) {
    /* Wait until UART1 TX FIFO is completely empty (TEMPTY bit = 0x08) */
    while ((Xil_In32(UART1_SR_ADDR) & UART_SR_TEMPTY) == 0U) { }
    for (volatile int d = 0; d < 50000; d++) { }
}

static void print_matrix_i32(const int32_t *C, uint32_t M, uint32_t N) {
    for (uint32_t r = 0U; r < M; r++) {
        xil_printf("  [");
        for (uint32_t c = 0U; c < N; c++) {
            xil_printf("%d%s", (int)C[r * N + c], (c + 1U < N) ? ", " : "");
        }
        xil_printf("]\r\n");
        uart_flush();
    }
}

static void print_stats(const char *label, const AccelStats *s) {
    unsigned int e2e_i  = (unsigned int)s->e2e_time_us;
    unsigned int e2e_f  = (unsigned int)((s->e2e_time_us - (double)e2e_i) * 100.0);
    unsigned int ovh_i  = (unsigned int)s->cpu_dma_overhead_us;
    unsigned int ovh_f  = (unsigned int)((s->cpu_dma_overhead_us - (double)ovh_i) * 100.0);
    unsigned int gops_i = (unsigned int)s->gops;
    unsigned int gops_f = (unsigned int)((s->gops - (double)gops_i) * 10000.0);

    xil_printf("--- %s STATS ---\r\n", label);
    uart_flush();
    xil_printf("  total_tiles         : %u\r\n", (unsigned int)s->total_tiles);
    uart_flush();
    xil_printf("  pl_cycles_sum       : %u (min=%u, max=%u)\r\n",
               (unsigned int)s->pl_cycles_sum,
               (unsigned int)s->pl_cycles_min,
               (unsigned int)s->pl_cycles_max);
    uart_flush();
    xil_printf("  e2e_time_us         : %u.%02u us\r\n", e2e_i, e2e_f);
    uart_flush();
    xil_printf("  cpu_dma_overhead_us : %u.%02u us\r\n", ovh_i, ovh_f);
    uart_flush();
    xil_printf("  dma_poll_iters      : %u\r\n", (unsigned int)s->dma_poll_iters);
    uart_flush();
    xil_printf("  err_flags           : 0x%08x\r\n", (unsigned int)s->err_flags);
    uart_flush();
    xil_printf("  ops                 : %u\r\n", (unsigned int)s->ops);
    uart_flush();
    xil_printf("  eff_gops            : %u.%04u GOPS\r\n\r\n", gops_i, gops_f);
    uart_flush();
}

static void run_case(const char *name,
                     int32_t *out_C,
                     AccelStats *stats,
                     uint32_t M, uint32_t N, uint32_t K,
                     uint8_t relu_en) {
    int rc = accel_run_gemm(mat_A, mat_B, out_C, M, N, K, relu_en, stats);

    xil_printf("========================================\r\n");
    uart_flush();
    xil_printf("%s (%ux%ux%u, ReLU=%u) -> rc=%d\r\n",
               name,
               (unsigned int)M,
               (unsigned int)N,
               (unsigned int)K,
               (unsigned int)relu_en,
               rc);
    uart_flush();

    if (rc == ACCEL_OK) {
        print_matrix_i32(out_C, M, N);
    }
    print_stats(name, stats);
}

int main(void) {
    init_platform();
    uart_flush();

    xil_printf("\r\n========================================\r\n");
    uart_flush();
    xil_printf(" Systolic Array Bare-Metal Driver\r\n");
    uart_flush();
    xil_printf(" PL_CLK: %u MHz | ACCEL: 0x%08x | DMA: 0x%08x\r\n",
               (unsigned int)(PL_CLK_HZ / 1000000U),
               (unsigned int)ACCEL_BASE_ADDR,
               (unsigned int)DMA_BASE_ADDR);
    uart_flush();
    xil_printf("========================================\r\n\r\n");
    uart_flush();

    if (accel_init() != ACCEL_OK) {
        xil_printf("[FATAL] accel_init() failed. Check bitstream / DMA SG mode.\r\n");
        uart_flush();
        cleanup_platform();
        return -1;
    }

    /* Case 1: 4x4 Identity (A x I4, ReLU=0) */
    for (uint32_t r = 0U; r < 4U; r++) {
        for (uint32_t c = 0U; c < 4U; c++) {
            mat_A[r * 4U + c] = (int8_t)((int)(r * 4U + c) - 8);
            mat_B[r * 4U + c] = (r == c) ? 1 : 0;
            mat_C_id[r * 4U + c] = 0;
        }
    }
    run_case("CASE 1: 4x4 Identity", mat_C_id, &stats_all[0], 4U, 4U, 4U, 0U);

    /* Case 2 & 3: 4x4 Signed Extremes (ReLU=0 and ReLU=1) */
    for (uint32_t r = 0U; r < 4U; r++) {
        for (uint32_t c = 0U; c < 4U; c++) {
            mat_A[r * 4U + c] = ((r + c) & 1U) ? -128 : 127;
            mat_B[r * 4U + c] = (r == c) ? -128 : 127;
            mat_C_ext_off[r * 4U + c] = 0;
            mat_C_ext_on[r * 4U + c]  = 0;
        }
    }
    run_case("CASE 2: 4x4 Signed Extremes (ReLU=0)", mat_C_ext_off, &stats_all[1], 4U, 4U, 4U, 0U);
    run_case("CASE 3: 4x4 Signed Extremes (ReLU=1)", mat_C_ext_on,  &stats_all[2], 4U, 4U, 4U, 1U);

    /* Case 4: 16x16x16 Multi-K Tiled */
    for (uint32_t r = 0U; r < 16U; r++) {
        for (uint32_t k = 0U; k < 16U; k++) {
            mat_A[r * 16U + k] = (int8_t)(((int)(r * 3U - k * 5U)) % 16);
        }
    }
    for (uint32_t k = 0U; k < 16U; k++) {
        for (uint32_t c = 0U; c < 16U; c++) {
            mat_B[k * 16U + c] = (int8_t)(((int)(c * 7U - k * 2U)) % 16);
        }
    }
    for (uint32_t i = 0U; i < 16U * 16U; i++) {
        mat_C_16x16[i] = 0;
    }
    run_case("CASE 4: 16x16x16 Multi-K Tiled", mat_C_16x16, &stats_all[3], 16U, 16U, 16U, 0U);

    /* Case 5: 19x27x13 Irregular Edge Tile */
    for (uint32_t r = 0U; r < 19U; r++) {
        for (uint32_t k = 0U; k < 13U; k++) {
            mat_A[r * 13U + k] = (int8_t)(((int)(r + k * 2U)) % 11 - 5);
        }
    }
    for (uint32_t k = 0U; k < 13U; k++) {
        for (uint32_t c = 0U; c < 27U; c++) {
            mat_B[k * 27U + c] = (int8_t)(((int)(c * 3U - k)) % 9 - 4);
        }
    }
    for (uint32_t i = 0U; i < 19U * 27U; i++) {
        mat_C_19x27[i] = 0;
    }
    run_case("CASE 5: 19x27x13 Irregular Edge Tile", mat_C_19x27, &stats_all[4], 19U, 27U, 13U, 0U);

    xil_printf("[DONE] All cases complete.\r\n");
    uart_flush();

    cleanup_platform();
    return 0;
}