module gpu
import rv32i_types::*;
(
    input   logic           clk,
    input   logic           rst,

    output  logic   [31:0]  imem_addr,
    output  logic   [3:0]   imem_rmask,
    input   logic   [31:0]  imem_rdata,
    input   logic           imem_resp,

    output  logic   [31:0]  dmem_addr,
    output  logic   [3:0]   dmem_rmask,
    output  logic   [3:0]   dmem_wmask,
    input   logic   [31:0]  dmem_rdata,
    output  logic   [31:0]  dmem_wdata,
    input   logic           dmem_resp
);

logic global_stall, dmem_stall, dresp_check;
logic [31:0] w_pc_next;
logic branch_taken, completed, accept;
logic [4:0]   rs1_s, rs2_s, rd_s;
logic [31:0]  rs1_v, rs2_v;
logic [31:0] wb_data, latched_rdata;
logic load_hazard;
// pipeline register declarations
if_id_t if_id, if_id_next;
id_ex_t id_ex, id_ex_next;
ex_mem_t ex_mem, ex_mem_next;
mem_wb_t mem_wb, mem_wb_next;
// current warp declarations
warp_id_t s_warp_id;
warp_state_t s_warp_state;
logic s_warp_ready;
// execute routing for simt instructions
logic [31:0] wspawn_count, wspawn_pc;
logic wspawn_en, tmc_en;
lane_mask_t tmc_mask;


assign load_hazard = (id_ex.valid && if_id.valid &&
    (id_ex.warp_id == if_id.warp_id) && (id_ex.opcode == op_b_load)) &&
    ((id_ex.rd_s != 0) &&
    ((id_ex.rd_s == rs1_s) ||
    (id_ex.rd_s == rs2_s)));

assign branch_taken = id_ex.valid & (
    (id_ex.opcode == op_b_br && ex_mem_next.cmp_en) ||
    id_ex.opcode == op_b_jal ||
    id_ex.opcode == op_b_jalr);

assign completed = !rst && id_ex.valid && !global_stall;
assign w_pc_next = branch_taken ? ex_mem_next.eff_addr : (id_ex.pc + 32'd4);

always_ff @(posedge clk) begin
        if (dmem_resp) begin
        dresp_check <= '1;
        latched_rdata <= dmem_rdata;
    end if(~global_stall) begin
        dresp_check <= '0;
    end if (rst) begin
        if_id <= '0;
        id_ex <= '0;
        ex_mem <= '0;
        mem_wb <= '0;
        dresp_check <= '0;
    end else begin
        if (~global_stall) begin
            if(load_hazard) begin
                id_ex <= '0;
                if_id <= if_id;
                ex_mem <= ex_mem_next;
                mem_wb <= mem_wb_next;
            end else begin
                if_id <= if_id_next;
                id_ex <= id_ex_next;
                ex_mem <= ex_mem_next;
                mem_wb <= mem_wb_next;
            end
        end
    end
end


assign dmem_stall = (~dresp_check & ~dmem_resp) & ex_mem.mem_check;
assign global_stall = dmem_stall;
logic pipeline_ready;
assign pipeline_ready = !global_stall && !load_hazard && !rst;
logic  regf_we;
assign regf_we = mem_wb.regf_we;

regfile regfile (
  .clk     (clk),
  .rst     (rst),
  .regf_we (regf_we),
  .global_stall(global_stall),
  .rd_v    (wb_data),
  .rs1_s   (rs1_s),
  .rs2_s   (rs2_s),
  .rd_s    (mem_wb.rd_s),
  .rs1_v   (rs1_v),
  .rs2_v   (rs2_v),
  .r_wid(if_id.warp_id),
  .w_wid(mem_wb.warp_id)
);

fetch s_fetch (
    .clk(clk),
    .rst(rst),
    .imem_addr  (imem_addr),
    .imem_rmask (imem_rmask),
    .imem_rdata (imem_rdata),
    .imem_resp  (imem_resp),
    .pc         (s_warp_state.pc),
    .if_id_next (if_id_next),
    .warp_id    (s_warp_id),
    .active_mask(s_warp_state.active_mask),
    .s_warp_ready(s_warp_ready),
    .accept(accept),
    .pipeline_ready(pipeline_ready)
);
decode s_decode (
    .rs1_s    (rs1_s),
    .rs2_s    (rs2_s),
    .rd_s     (rd_s),
    .if_id    (if_id),
    .id_ex_next(id_ex_next)
    );

execute s_execute (
    .rs1_v    (rs1_v),
    .rs2_v    (rs2_v),
    .id_ex      (id_ex),
    .ex_mem_next(ex_mem_next),
    .ex_mem(ex_mem),
    .mem_wb(mem_wb),
    .wspawn_count(wspawn_count),
    .wspawn_pc(wspawn_pc),
    .wspawn_en(wspawn_en),
    .tmc_en(tmc_en),
    .tmc_mask(tmc_mask)
);
memory s_memory (
    .dmem_addr  (dmem_addr),
    .dmem_rmask (dmem_rmask),
    .dmem_wmask (dmem_wmask),
    .dmem_wdata (dmem_wdata),
    .mem_rdata  (dmem_rdata),
    .dmem_resp  (dmem_resp),
    .latched_rdata(latched_rdata),
    .dresp_check(dresp_check),
    .ex_mem (ex_mem),
    .mem_wb_next(mem_wb_next)
);

writeback s_writeback (
    .mem_wb (mem_wb),
    .wb_data (wb_data)
);

warp_control warp_controller (
    .clk(clk),
    .rst(rst),
    .accept(accept),
    .completed(completed),
    .completed_warp_id(id_ex.warp_id),
    .next_pc(w_pc_next),
    .selected_warp_state(s_warp_state),
    .selected_warp_id(s_warp_id),
    .selected_warp_ready(s_warp_ready),
    .wspawn_count(wspawn_count),
    .wspawn_pc(wspawn_pc),
    .wspawn_en(wspawn_en),
    .tmc_en(tmc_en),
    .tmc_mask(tmc_mask)
);
endmodule : gpu
