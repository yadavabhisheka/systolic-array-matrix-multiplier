#ifndef DMA_DRIVER_H
#define DMA_DRIVER_H

#include <stdint.h>

/* Return codes */
#define DMA_OK              0
#define DMA_ERR_BAD_MODE    (-1)
#define DMA_ERR_BAD_LEN     (-2)
#define DMA_ERR_HW          (-3)
#define DMA_ERR_TIMEOUT     (-4)

/* Default polling timeout iterations (conservative for 100 MHz PL + A9) */
#define DMA_DEFAULT_TIMEOUT 5000000U

/* Initialize and soft-reset AXI DMA in Simple/Direct Register mode */
int dma_init(uint32_t timeout_iters);

/* Soft-reset both MM2S and S2MM channels and clear status flags */
int dma_reset(uint32_t timeout_iters);

/* Start a direct-register S2MM (PL -> DDR3) transfer. Does not wait. */
int dma_start_s2mm(uintptr_t dst_addr, uint32_t len_bytes);

/* Start a direct-register MM2S (DDR3 -> PL) transfer. Does not wait. */
int dma_start_mm2s(uintptr_t src_addr, uint32_t len_bytes);

/* Poll MM2S until Idle or error/timeout. Increments *poll_iters if non-NULL. */
int dma_wait_mm2s(uint32_t timeout_iters, uint32_t *poll_iters, uint32_t *sr_out);

/* Poll S2MM until Idle or error/timeout. Increments *poll_iters if non-NULL. */
int dma_wait_s2mm(uint32_t timeout_iters, uint32_t *poll_iters, uint32_t *sr_out);

#endif /* DMA_DRIVER_H */