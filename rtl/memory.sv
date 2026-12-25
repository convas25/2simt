module memory
import rv32i_types::*;
(
    input logic clk, rst,
    input ex_mem_t ex_mem,
    output mem_wb_t mem_wb_next,
    output logic dmem_stall
);
    logic done;
    lane_word_t load_data, wb_data;
    logic [NUM_BANKS-1:0] req_valid, resp_valid;
    bank_row_t row_addr;
    bank_word_t wdata, rdata;
    bank_byte_mask_t wmask;
    assign wb_data = (ex_mem.opcode == op_b_load) ? load_data : ex_mem.wb_data;
    assign dmem_stall = ex_mem.valid && ex_mem.mem_check && !done;
    lsu lsu (
        // pipeline facing
        .clk(clk),
        .rst(rst),
        .ex_mem(ex_mem),
        .done(done),
        .load_data(load_data),
        // scratchpad facing
        .rdata(rdata),
        .resp_valid(resp_valid),
        .req_valid(req_valid),
        .row_addr(row_addr),
        .wmask(wmask),
        .wdata(wdata)
    );
    scratchpad dmem (
        .clk(clk),
        .rst(rst),
        .req_valid(req_valid),
        .row_addr(row_addr),
        .wdata(wdata),
        .wmask(wmask),
        .rdata(rdata),
        .resp_valid(resp_valid)
    );
    always_comb begin
        mem_wb_next.pc = ex_mem.pc;
        mem_wb_next.next_pc = ex_mem.next_pc;
        mem_wb_next.instruction = ex_mem.instruction;
        mem_wb_next.valid = ex_mem.valid;
        mem_wb_next.rs1_v = ex_mem.rs1_v;
        mem_wb_next.rs2_v = ex_mem.rs2_v;
        mem_wb_next.rs1_s = ex_mem.rs1_s;
        mem_wb_next.rs2_s = ex_mem.rs2_s;
        mem_wb_next.rd_s = ex_mem.rd_s;
        mem_wb_next.wb_data = wb_data;
        mem_wb_next.regf_we = ex_mem.regf_we;
        mem_wb_next.dmem_wmask = ex_mem.dmem_wmask;
        mem_wb_next.dmem_rmask = ex_mem.dmem_rmask;
        mem_wb_next.mem_addr = ex_mem.mem_addr;
        mem_wb_next.store_data = ex_mem.store_data;
        mem_wb_next.load_data = load_data;
        mem_wb_next.dmem_rdata = '0;
        mem_wb_next.active_mask = ex_mem.active_mask;
        mem_wb_next.warp_id = ex_mem.warp_id;
    end
endmodule : memory
