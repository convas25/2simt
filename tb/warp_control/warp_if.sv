// Group related signals into one instance, necessary in UVM in order to manage
// all signals together. Clk is input as tb_top generates that, all other in/out
// in warp_control.sv is declared normally.
/*
These signals will carry info between verif environment and DUT
    logic rst, accept, completed;
    warp_id_t completed_warp_id;
    logic [31:0] next_pc;
    warp_state_t selected_warp_state;
    warp_id_t selected_warp_id;
    lane_mask_t tmc_mask;
    logic [31:0] wspawn_count, wspawn_pc;
    logic wspawn_en, tmc_en;
    lane_mask_t tmc_mask;
*/

interface warp_if
import rv32i_types::*;
(
    input clk
);
    logic rst, accept, completed;
    warp_id_t completed_warp_id;
    logic [31:0] next_pc;
    warp_state_t selected_warp_state;
    warp_id_t selected_warp_id;
    logic selected_warp_ready;
    logic [31:0] wspawn_count, wspawn_pc;
    logic wspawn_en, tmc_en;
    lane_mask_t tmc_mask;
endinterface