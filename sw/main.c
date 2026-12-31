#include <stdint.h>
#include "platform.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "accel_regs.h"
#include "accel_runner.h"

#define MAX_M 32U
#define MAX_N 32U
#define MAX_K 32U
#define NUM_TESTS 8

#define UART1_SR_ADDR  0xE000102CU
#define UART_SR_TEMPTY 0x08U

/* Shared input & reference buffers in DDR3 */
static int8_t  mat_A[MAX_M * MAX_K];
static int8_t  mat_B[MAX_K * MAX_N];
static int32_t mat_C_hw[MAX_M * MAX_N];
static int32_t mat_C_ref[MAX_M * MAX_N];

typedef struct {
    const char *name;
    uint32_t    M;
    uint32_t    N;
    uint32_t    K;
    uint8_t     relu_en;
    int         rc;
    int         mismatches;
    int         passed;
    AccelStats  stats;
} TestRecord;

static TestRecord results[NUM_TESTS];
static int g_pass_cnt = 0;
static int g_fail_cnt = 0;

static void uart_flush(void) {
    /* Wait until UART1 TX FIFO is completely empty (TEMPTY bit = 0x08) */
    while ((Xil_In32(UART1_SR_ADDR) & UART_SR_TEMPTY) == 0U) { }
    for (volatile int d = 0; d < 50000; d++) { }
}

/* Exact CPU golden model (signed INT8 x INT8 -> INT32 + optional ReLU) */
static void golden_gemm_i8(const int8_t *A,
                           const int8_t *B,
                           int32_t *C,
                           uint32_t M,
                           uint32_t N,
                           uint32_t K,
                           uint8_t relu_en) {
    for (uint32_t r = 0U; r < M; r++) {
        for (uint32_t c = 0U; c < N; c++) {
            int32_t acc = 0;
            for (uint32_t k = 0U; k < K; k++) {
                acc += (int32_t)A[r * K + k] * (int32_t)B[k * N + c];
            }
            if (relu_en && acc < 0) {
                acc = 0;
            }
            C[r * N + c] = acc;
        }
    }
}

static int compare_matrices(const int32_t *hw,
                            const int32_t *ref,
                            uint32_t M,
                            uint32_t N) {
    int mismatches = 0;
    for (uint32_t r = 0U; r < M; r++) {
        for (uint32_t c = 0U; c < N; c++) {
            int32_t got = hw[r * N + c];
            int32_t exp = ref[r * N + c];
            if (got != exp) {
                if (mismatches < 5) {
                    xil_printf("    MISMATCH C[%u][%u]: hw=%d ref=%d\r\n",
                               (unsigned int)r, (unsigned int)c, (int)got, (int)exp);
                    uart_flush();
                }
                mismatches++;
            }
        }
    }
    return mismatches;
}

static void print_matrix_i32(const char *title, const int32_t *C, uint32_t M, uint32_t N) {
    xil_printf("  %s:\r\n", title);
    uart_flush();
    for (uint32_t r = 0U; r < M; r++) {
        xil_printf("    [");
        for (uint32_t c = 0U; c < N; c++) {
            xil_printf("%d%s", (int)C[r * N + c], (c + 1U < N) ? ", " : "");
        }
        xil_printf("]\r\n");
        uart_flush();
    }
}

static void run_and_check(int idx,
                          const char *name,
                          uint32_t M,
                          uint32_t N,
                          uint32_t K,
                          uint8_t relu_en,
                          int print_mat) {
    TestRecord *rec = &results[idx];
    rec->name    = name;
    rec->M       = M;
    rec->N       = N;
    rec->K       = K;
    rec->relu_en = relu_en;

    /* Clear output buffers before run */
    for (uint32_t i = 0U; i < M * N; i++) {
        mat_C_hw[i]  = 0;
        mat_C_ref[i] = 0;
    }

    /* 1. Compute golden reference on ARM CPU */
    golden_gemm_i8(mat_A, mat_B, mat_C_ref, M, N, K, relu_en);

    /* 2. Run on PL systolic array accelerator */
    rec->rc = accel_run_gemm(mat_A, mat_B, mat_C_hw, M, N, K, relu_en, &rec->stats);

    /* 3. Compare hardware output against golden model */
    if (rec->rc == ACCEL_OK) {
        rec->mismatches = compare_matrices(mat_C_hw, mat_C_ref, M, N);
        rec->passed     = (rec->mismatches == 0) ? 1 : 0;
    } else {
        rec->mismatches = (int)(M * N);
        rec->passed     = 0;
    }

    if (rec->passed) {
        g_pass_cnt++;
    } else {
        g_fail_cnt++;
    }

    unsigned int e2e_i  = (unsigned int)rec->stats.e2e_time_us;
    unsigned int e2e_f  = (unsigned int)((rec->stats.e2e_time_us - (double)e2e_i) * 100.0);
    unsigned int ovh_i  = (unsigned int)rec->stats.cpu_dma_overhead_us;
    unsigned int ovh_f  = (unsigned int)((rec->stats.cpu_dma_overhead_us - (double)ovh_i) * 100.0);
    unsigned int gops_i = (unsigned int)rec->stats.gops;
    unsigned int gops_f = (unsigned int)((rec->stats.gops - (double)gops_i) * 10000.0);

    xil_printf("========================================\r\n");
    uart_flush();
    xil_printf("[%s] %s (%ux%ux%u, ReLU=%u) | rc=%d | mismatches=%d/%u\r\n",
               rec->passed ? "PASS" : "FAIL",
               name,
               (unsigned int)M, (unsigned int)N, (unsigned int)K,
               (unsigned int)relu_en,
               rec->rc,
               rec->mismatches,
               (unsigned int)(M * N));
    uart_flush();

    if (print_mat && rec->rc == ACCEL_OK) {
        print_matrix_i32("HW Output C", mat_C_hw, M, N);
    }

    xil_printf("  tiles=%u | pl_cycles=%u (min=%u, max=%u) | dma_polls=%u | err=0x%08x\r\n",
               (unsigned int)rec->stats.total_tiles,
               (unsigned int)rec->stats.pl_cycles_sum,
               (unsigned int)rec->stats.pl_cycles_min,
               (unsigned int)rec->stats.pl_cycles_max,
               (unsigned int)rec->stats.dma_poll_iters,
               (unsigned int)rec->stats.err_flags);
    uart_flush();
    xil_printf("  e2e=%u.%02u us | ovh=%u.%02u us | ops=%u | eff_gops=%u.%04u\r\n",
               e2e_i, e2e_f, ovh_i, ovh_f,
               (unsigned int)rec->stats.ops,
               gops_i, gops_f);
    uart_flush();
}

static void print_final_report(void) {
    xil_printf("\r\n================================================================================\r\n");
    uart_flush();
    xil_printf(" FINAL VERIFICATION & PERFORMANCE REPORT\r\n");
    uart_flush();
    xil_printf(" PL_CLK: %u MHz | ACCEL: 0x%08x | DMA: 0x%08x\r\n",
               (unsigned int)(PL_CLK_HZ / 1000000U),
               (unsigned int)ACCEL_BASE_ADDR,
               (unsigned int)DMA_BASE_ADDR);
    uart_flush();
    xil_printf("--------------------------------------------------------------------------------\r\n");
    uart_flush();
    xil_printf("Case  Dims        ReLU  Tiles  PL_Cyc    E2E(us)   Ovh(us)   GOPS     Status\r\n");
    uart_flush();
    xil_printf("--------------------------------------------------------------------------------\r\n");
    uart_flush();

    for (int i = 0; i < NUM_TESTS; i++) {
        TestRecord *r = &results[i];
        unsigned int e2e_i  = (unsigned int)r->stats.e2e_time_us;
        unsigned int e2e_f  = (unsigned int)((r->stats.e2e_time_us - (double)e2e_i) * 100.0);
        unsigned int ovh_i  = (unsigned int)r->stats.cpu_dma_overhead_us;
        unsigned int ovh_f  = (unsigned int)((r->stats.cpu_dma_overhead_us - (double)ovh_i) * 100.0);
        unsigned int gops_i = (unsigned int)r->stats.gops;
        unsigned int gops_f = (unsigned int)((r->stats.gops - (double)gops_i) * 10000.0);

        xil_printf("T%d    %2ux%2ux%2u    %u     %3u    %6u    %4u.%02u   %4u.%02u   %u.%04u   %s\r\n",
                   i + 1,
                   (unsigned int)r->M, (unsigned int)r->N, (unsigned int)r->K,
                   (unsigned int)r->relu_en,
                   (unsigned int)r->stats.total_tiles,
                   (unsigned int)r->stats.pl_cycles_sum,
                   e2e_i, e2e_f,
                   ovh_i, ovh_f,
                   gops_i, gops_f,
                   r->passed ? "PASS" : "FAIL");
        uart_flush();
    }

    xil_printf("--------------------------------------------------------------------------------\r\n");
    uart_flush();
    xil_printf(" [SUMMARY] TOTAL=%d | PASS=%d | FAIL=%d\r\n",
               NUM_TESTS, g_pass_cnt, g_fail_cnt);
    uart_flush();
    xil_printf("================================================================================\r\n");
    uart_flush();
}

static void fill_pattern(uint32_t M, uint32_t N, uint32_t K, int mod_a, int mod_b) {
    for (uint32_t r = 0U; r < M; r++) {
        for (uint32_t k = 0U; k < K; k++) {
            mat_A[r * K + k] = (int8_t)(((int)(r * 3U - k * 5U)) % mod_a);
        }
    }
    for (uint32_t k = 0U; k < K; k++) {
        for (uint32_t c = 0U; c < N; c++) {
            mat_B[k * N + c] = (int8_t)(((int)(c * 7U - k * 2U)) % mod_b);
        }
    }
}

int main(void) {
    init_platform();
    uart_flush();

    xil_printf("\r\n========================================\r\n");
    uart_flush();
    xil_printf(" Systolic Array Verification & Benchmark\r\n");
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

    /* T1: 4x4 Identity (A x I4, ReLU=0) */
    for (uint32_t r = 0U; r < 4U; r++) {
        for (uint32_t c = 0U; c < 4U; c++) {
            mat_A[r * 4U + c] = (int8_t)((int)(r * 4U + c) - 8);
            mat_B[r * 4U + c] = (r == c) ? 1 : 0;
        }
    }
    run_and_check(0, "4x4 Identity", 4U, 4U, 4U, 0U, 1);

    /* T2 & T3: 4x4 Signed Extremes (-128 / 127) with ReLU=0 and ReLU=1 */
    for (uint32_t r = 0U; r < 4U; r++) {
        for (uint32_t c = 0U; c < 4U; c++) {
            mat_A[r * 4U + c] = ((r + c) & 1U) ? -128 : 127;
            mat_B[r * 4U + c] = (r == c) ? -128 : 127;
        }
    }
    run_and_check(1, "4x4 Signed Extremes (ReLU=0)", 4U, 4U, 4U, 0U, 1);
    run_and_check(2, "4x4 Signed Extremes (ReLU=1)", 4U, 4U, 4U, 1U, 1);

    /* T4: 6x5x7 Small Rectangular Edge Padding */
    fill_pattern(6U, 5U, 7U, 13, 11);
    run_and_check(3, "6x5x7 Edge Pad (ReLU=0)", 6U, 5U, 7U, 0U, 0);

    /* T5: 16x16x16 Multi-K Tiled (ReLU=0) */
    fill_pattern(16U, 16U, 16U, 16, 16);
    run_and_check(4, "16x16x16 Multi-K (ReLU=0)", 16U, 16U, 16U, 0U, 0);

    /* T6: 16x16x16 Multi-K Tiled (ReLU=1) */
    run_and_check(5, "16x16x16 Multi-K (ReLU=1)", 16U, 16U, 16U, 1U, 0);

    /* T7: 19x27x13 Irregular Edge Tile (ReLU=0) */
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
    run_and_check(6, "19x27x13 Edge Tile (ReLU=0)", 19U, 27U, 13U, 0U, 0);

    /* T8: 32x32x32 Larger Multi-K Benchmark (512 tiles, 65,536 ops) */
    fill_pattern(32U, 32U, 32U, 15, 13);
    run_and_check(7, "32x32x32 Tiled (ReLU=0)", 32U, 32U, 32U, 0U, 0);

    print_final_report();

    xil_printf("[DONE] Verification suite finished.\r\n");
    uart_flush();

    cleanup_platform();
    return (g_fail_cnt == 0) ? 0 : -1;
}