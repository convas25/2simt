module fetch
import rv32i_types::*;
(
    input logic clk, rst, s_warp_ready, pipeline_ready,
    output  logic   [31:0]  imem_addr,
    output  logic   [3:0]   imem_rmask,
    input   logic   [31:0]  imem_rdata,
    input   logic           imem_resp,
    input  logic   [31:0]  pc,
    output if_id_t if_id_next,
    input warp_id_t warp_id,
    input lane_mask_t active_mask,
    output logic accept
);
typedef enum logic [1:0] {
    IDLE, WAITING, HOLDING
} state_t;

state_t state, next_state;
logic [31:0] saved_pc, saved_imem_rdata;
warp_id_t saved_warp_id;
lane_mask_t lane_mask;
assign imem_rmask = ((state == WAITING) && !rst) ? '1 : '0;
// state machine to save accepted warp
always_comb begin 
    next_state = state;
    accept = '0;
    unique case (state)
        IDLE: begin
            if(s_warp_ready) begin
                next_state = WAITING;
                if(!rst) accept = '1;
            end else begin
                next_state = IDLE;
            end
        end
        WAITING: begin
            if(imem_resp) begin
                next_state = HOLDING;
            end else begin
                next_state = WAITING;
            end
        end
        HOLDING: begin
            if(pipeline_ready) begin
                next_state = IDLE;
            end else begin
                next_state = HOLDING;
            end
        end
    endcase
end
always_ff @(posedge clk) begin
    if(rst) begin
        state <= IDLE;
    end else begin
        state <= next_state;
        if(accept) begin
            saved_warp_id <= warp_id;
            saved_pc <= pc;
            lane_mask <= active_mask;
        end
        if(state == WAITING && imem_resp) begin
            saved_imem_rdata <= imem_rdata;
        end
    end
end
always_comb begin
    imem_addr = saved_pc;
    if_id_next.valid = (state == HOLDING);
    if_id_next.pc = saved_pc;
    if_id_next.next_pc = saved_pc + 32'd4;
    if_id_next.instruction = saved_imem_rdata;
    if_id_next.active_mask = lane_mask;
    if_id_next.warp_id = saved_warp_id;
end



endmodule : fetch
