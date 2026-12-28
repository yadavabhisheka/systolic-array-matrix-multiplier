#include "dma_driver.h"
#include "accel_regs.h"

int dma_reset(uint32_t timeout_iters) {
    /* Setting Reset in either DMACR resets both MM2S and S2MM engines */
    dma_write(DMA_MM2S_DMACR, DMA_CR_RESET);

    uint32_t iters = timeout_iters;
    while (dma_read(DMA_MM2S_DMACR) & DMA_CR_RESET) {
        if (--iters == 0U) {
            return DMA_ERR_TIMEOUT;
        }
    }

    /* Clear any sticky IRQ flags */
    dma_write(DMA_MM2S_DMASR, DMA_SR_IRQ_ALL_W1C);
    dma_write(DMA_S2MM_DMASR, DMA_SR_IRQ_ALL_W1C);
    return DMA_OK;
}

int dma_init(uint32_t timeout_iters) {
    /* Verify Scatter-Gather is disabled (Direct Register Mode) */
    if ((dma_read(DMA_MM2S_DMASR) & DMA_SR_SG_INCLD) ||
        (dma_read(DMA_S2MM_DMASR) & DMA_SR_SG_INCLD)) {
        return DMA_ERR_BAD_MODE;
    }

    int rc = dma_reset(timeout_iters);
    if (rc != DMA_OK) {
        return rc;
    }

    /* Enable Run/Stop on both channels (no interrupts, polling mode) */
    dma_write(DMA_MM2S_DMACR, DMA_CR_RS);
    dma_write(DMA_S2MM_DMACR, DMA_CR_RS);

    return DMA_OK;
}

int dma_start_s2mm(uintptr_t dst_addr, uint32_t len_bytes) {
    if (len_bytes == 0U || len_bytes > DMA_MAX_LEN_BYTES) {
        return DMA_ERR_BAD_LEN;
    }

    /* Ensure S2MM is running and clear stale status flags */
    dma_write(DMA_S2MM_DMASR, DMA_SR_IRQ_ALL_W1C);
    if (!(dma_read(DMA_S2MM_DMACR) & DMA_CR_RS)) {
        dma_write(DMA_S2MM_DMACR, DMA_CR_RS);
    }

    /* Writing LENGTH last triggers the transfer */
    dma_write(DMA_S2MM_DA, (uint32_t)dst_addr);
    dma_write(DMA_S2MM_LENGTH, len_bytes);
    return DMA_OK;
}

int dma_start_mm2s(uintptr_t src_addr, uint32_t len_bytes) {
    if (len_bytes == 0U || len_bytes > DMA_MAX_LEN_BYTES) {
        return DMA_ERR_BAD_LEN;
    }

    /* Ensure MM2S is running and clear stale status flags */
    dma_write(DMA_MM2S_DMASR, DMA_SR_IRQ_ALL_W1C);
    if (!(dma_read(DMA_MM2S_DMACR) & DMA_CR_RS)) {
        dma_write(DMA_MM2S_DMACR, DMA_CR_RS);
    }

    /* Writing LENGTH last triggers the transfer */
    dma_write(DMA_MM2S_SA, (uint32_t)src_addr);
    dma_write(DMA_MM2S_LENGTH, len_bytes);
    return DMA_OK;
}

static int dma_poll_channel(uint32_t sr_offset,
                            uint32_t timeout_iters,
                            uint32_t *poll_iters,
                            uint32_t *sr_out) {
    uint32_t iters = 0U;
    uint32_t sr;

    while (1) {
        sr = dma_read(sr_offset);
        iters++;

        if (sr & DMA_SR_ERR_MASK) {
            if (poll_iters) *poll_iters += iters;
            if (sr_out) *sr_out = sr;
            return DMA_ERR_HW;
        }

        if ((sr & DMA_SR_IDLE) || (sr & DMA_SR_IOC_IRQ)) {
            /* Clear IOC flag */
            dma_write(sr_offset, DMA_SR_IOC_IRQ);
            if (poll_iters) *poll_iters += iters;
            if (sr_out) *sr_out = sr;
            return DMA_OK;
        }

        if (iters >= timeout_iters) {
            if (poll_iters) *poll_iters += iters;
            if (sr_out) *sr_out = sr;
            return DMA_ERR_TIMEOUT;
        }
    }
}

int dma_wait_mm2s(uint32_t timeout_iters, uint32_t *poll_iters, uint32_t *sr_out) {
    return dma_poll_channel(DMA_MM2S_DMASR, timeout_iters, poll_iters, sr_out);
}

int dma_wait_s2mm(uint32_t timeout_iters, uint32_t *poll_iters, uint32_t *sr_out) {
    return dma_poll_channel(DMA_S2MM_DMASR, timeout_iters, poll_iters, sr_out);
}