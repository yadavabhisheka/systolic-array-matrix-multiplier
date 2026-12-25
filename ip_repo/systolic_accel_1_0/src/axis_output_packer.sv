`timescale 1ns/1ps
import accelerator_pkg::*;
module axis_output_packer(
//system
    input logic clk,
    input logic rst,
//FSM_CONTROL
    input logic drain_en,
    input logic [4:0]c_tile_id,
    input dim_t valid_m,
    input dim_t valid_n,
//BRAM_Read
    output logic host_c_rd_en,
    output logic [8:0]host_c_rd_addr,
    input acc_t host_c_rd_data,
//M_AXIS_Master
    output logic [AXIS_W-1:0] m_axis_tdata,
    output logic m_axis_tvalid,
    input logic m_axis_tready,
    output logic m_axis_tlast,
    output logic drain_done
    
);
typedef enum logic [1:0] {OP_IDLE,OP_READ,OP_SEND} state_e;
logic [1:0]r,c;
logic [1:0]next_r,next_c;
logic is_last_elem;

state_e state;

always_comb begin
    is_last_elem = (dim_t'(r) == (valid_m - 3'd1))&&(dim_t'(c)==(valid_n - 3'd1));
    if(dim_t'(c)==(valid_n - 3'd1))begin
        next_c = 2'd0;
        next_r = r + 2'd1;
    end else begin
        next_r = r;
        next_c = c + 2'd1;
    end
    host_c_rd_en = 1'b0;
    host_c_rd_addr = 9'd0;
    if((state==OP_IDLE)&&drain_en)begin
        host_c_rd_en = 1'b1;
        host_c_rd_addr = {c_tile_id , 2'd0, 2'd0};
    end
    if((state == OP_SEND)&&m_axis_tvalid&&m_axis_tready &&!m_axis_tlast)begin
        host_c_rd_en = 1'b1;
        host_c_rd_addr = {c_tile_id ,next_r,next_c};
    end
end

always_ff @( posedge clk ) begin 
    drain_done <= 1'b0;
    if(rst)begin
        state<=OP_IDLE;
        r <= 2'd0;
        c <= 2'd0;
        m_axis_tdata <= '0;
        m_axis_tvalid <= 1'b0;
        m_axis_tlast <= 1'b0;
    end else begin
        case (state)
            OP_IDLE: begin
                 if(drain_en)begin
                        r <= 2'd0;
                        c <= 2'd0;
                        state <= OP_READ;
            end
            end
            OP_READ: begin
                m_axis_tdata <= host_c_rd_data;
                m_axis_tvalid <= 1'b1;
                m_axis_tlast <= is_last_elem;
                state <= OP_SEND;
            end
            OP_SEND: begin
                if(m_axis_tvalid && m_axis_tready)begin
                    if(m_axis_tlast)begin
                        m_axis_tvalid <= 1'b0;
                        m_axis_tlast <= 1'b0;
                        drain_done <= 1'b1;
                        state <= OP_IDLE;
                    end else begin
                        r <= next_r;
                        c <= next_c;
                        m_axis_tvalid <= 1'b0;
                        state <= OP_READ;
                    end
                end
            end
        endcase
    end
end

endmodule