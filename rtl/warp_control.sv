module warp_control
import rv32i_types::*;
(
    input clk, rst,
    input logic accept, completed,
    input warp_id_t completed_warp_id,
    input logic [31:0] next_pc,
    output warp_state_t selected_warp_state,
    output warp_id_t selected_warp_id,
    output logic selected_warp_ready,
    input logic [31:0] wspawn_count, wspawn_pc,
    input logic wspawn_en, tmc_en, split_en, join_en,
    input lane_mask_t tmc_mask, then_mask, else_mask
);
    warp_state_t warps [NUM_WARPS];
    // round robin arbitration for warp selection
    warp_id_t next_start;
    int unsigned candidate;
    // divergence stack signal declarations
    logic [$clog2(STACK_DEPTH + 1) - 1:0] stack_p [NUM_WARPS];
    div_stack_entry_t divergence_stack [NUM_WARPS][STACK_DEPTH];
    localparam int STACK_IDX_W = (STACK_DEPTH > 1) ? $clog2(STACK_DEPTH) : 1;
    logic [STACK_IDX_W-1:0] push_idx, pop_idx;

    assign push_idx = STACK_IDX_W'(stack_p[completed_warp_id]);
    assign pop_idx = STACK_IDX_W'(stack_p[completed_warp_id] - 1'b1);

    always_comb begin
        selected_warp_ready = 1'b0;
        selected_warp_id = '0;
        selected_warp_state = '0;
        candidate = 0;
        for (int offset = 0; offset < NUM_WARPS; offset++) begin
            candidate = (int'(next_start) + offset) % NUM_WARPS;
            if (!selected_warp_ready && warps[candidate].valid
                && !warps[candidate].stalled
                && (|warps[candidate].active_mask)) begin
                selected_warp_ready = 1'b1;
                selected_warp_id = warp_id_t'(candidate);
                selected_warp_state = warps[candidate];
            end
        end
    end
    always_ff @(posedge clk) begin
        if (rst) begin
            next_start <= '0;
        end else if (selected_warp_ready && accept) begin
            if (selected_warp_id == warp_id_t'(NUM_WARPS - 1))
                next_start <= '0;
            else
                next_start <= selected_warp_id + warp_id_t'(1);
        end
    end
    always_ff @(posedge clk) begin
        // reset behavior: warp 0 is valid and gets starting pc 0xaaaaa000
        // all others are zeroed out
        if(rst) begin
            for(int i = 0; i < NUM_WARPS; i++) begin
                stack_p[i] <= '0;
                if(i == 0) begin
                    warps[i].valid <= '1;
                    warps[i].stalled <= '0;
                    warps[i].pc <= 32'haaaaa000;
                    warps[i].active_mask <= lane_mask_t'(1);
                end else begin
                    warps[i].valid <= '0;
                    warps[i].stalled <= '0;
                    warps[i].pc <= 32'h00000000;
                    warps[i].active_mask <= lane_mask_t'(0);
                end
            end
        end else begin
            if(selected_warp_ready && accept) warps[selected_warp_id].stalled <= '1;
            if(completed) begin
                warps[completed_warp_id].pc <= next_pc;
                warps[completed_warp_id].stalled <= '0;
                if(wspawn_en) begin
                    for(int unsigned i = 1; i < NUM_WARPS; i++) begin
                        if(i < wspawn_count) begin
                            if(warps[i].valid == '0) begin
                                warps[i].valid <= '1;
                                warps[i].stalled <= '0;
                                warps[i].pc <= wspawn_pc;
                                warps[i].active_mask <= lane_mask_t'(1);
                            end
                        end
                    end
                end
                if(tmc_en) begin
                    if(tmc_mask == '0) warps[completed_warp_id].valid <= '0;
                    warps[completed_warp_id].active_mask <= tmc_mask;
                end
                if(split_en) begin
                    if(int'(stack_p[completed_warp_id]) < STACK_DEPTH) begin
                        if(|then_mask && |else_mask) begin
                            divergence_stack[completed_warp_id][push_idx].original_mask
                            <= warps[completed_warp_id].active_mask;
                            divergence_stack[completed_warp_id][push_idx].else_mask
                            <= else_mask;
                            divergence_stack[completed_warp_id][push_idx].else_pc
                            <= next_pc;
                            divergence_stack[completed_warp_id][push_idx].else_pending
                            <= 1'b1;
                            stack_p[completed_warp_id] <= stack_p[completed_warp_id] + 1'b1;
                            warps[completed_warp_id].active_mask <= then_mask;
                        end else begin
                            divergence_stack[completed_warp_id][push_idx].original_mask
                            <= warps[completed_warp_id].active_mask;
                            divergence_stack[completed_warp_id][push_idx].else_pending <= 0;
                            stack_p[completed_warp_id] <= stack_p[completed_warp_id] + 1'b1;
                        end
                    end
                end
                if(join_en) begin
                    if(stack_p[completed_warp_id] > 0) begin
                        if(divergence_stack[completed_warp_id][pop_idx].else_pending) begin
                            warps[completed_warp_id].active_mask <= divergence_stack[completed_warp_id][pop_idx].else_mask;
                            warps[completed_warp_id].pc <= divergence_stack[completed_warp_id][pop_idx].else_pc;
                            divergence_stack[completed_warp_id][pop_idx].else_pending <= '0;
                        end else begin
                            warps[completed_warp_id].active_mask <= divergence_stack[completed_warp_id][pop_idx].original_mask;
                            stack_p[completed_warp_id] <= stack_p[completed_warp_id] - 1;
                        end
                    end
                end
            end
        end
    end
endmodule : warp_control
