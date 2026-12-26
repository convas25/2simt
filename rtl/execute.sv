module execute
import rv32i_types::*;
(
    input   id_ex_t id_ex,
    output  ex_mem_t ex_mem_next,
    input ex_mem_t ex_mem,
    input mem_wb_t mem_wb,
    input lane_word_t rs1_v, rs2_v,
    output logic [31:0] wspawn_count, wspawn_pc,
    output logic wspawn_en, tmc_en, split_en, join_en,
    output lane_mask_t tmc_mask, then_mask, else_mask

);

  logic [31:0] inst, pc, op1, op2, target_pc;
  logic [2:0] funct3;
  rv32i_opcode opcode;
  lane_word_t rs1_vnew, rs2_vnew, wb_data, mem_addr, eff_addr, store_data;
  lane_byte_mask_t mem_rmask, mem_wmask;
  lane_mask_t cmp_en, mem_check;

  assign inst = id_ex.instruction;
  assign opcode = id_ex.opcode;
  assign funct3 = inst[14:12];
  assign pc = id_ex.pc;

  // generate each execution lane
  generate
    for(genvar i = 0; i < NUM_LANES; i++) begin : exec_lanes
      execute_lane #(
        .LANE_ID(i)
      ) lane (
        .id_ex(id_ex),
        .ex_mem(ex_mem),
        .mem_wb(mem_wb),
        .rs1_v(rs1_v[i]),
        .rs2_v(rs2_v[i]),
        .rs1_vnew(rs1_vnew[i]),
        .rs2_vnew(rs2_vnew[i]),
        .wb_data(wb_data[i]),
        .mem_addr(mem_addr[i]),
        .eff_addr(eff_addr[i]),
        .store_data(store_data[i]),
        .mem_rmask(mem_rmask[i]),
        .mem_wmask(mem_wmask[i]),
        .cmp_en(cmp_en[i]),
        .mem_check(mem_check[i])
      );
    end
  endgenerate


  always_comb begin
    op1 = '0;
    op2 = '0;
    target_pc = id_ex.next_pc;
    for (int l = NUM_LANES - 1; l >= 0; l--) begin
      if (id_ex.active_mask[l]) begin
        op1 = rs1_vnew[l];
        op2 = rs2_vnew[l];
        target_pc = eff_addr[l];
      end
    end
  end

  always_comb begin
    wspawn_en = '0;
    wspawn_pc = '0;
    wspawn_count = '0;
    tmc_en = '0;
    split_en = '0;
    join_en = '0;
    tmc_mask = '0;
    then_mask = '0;
    else_mask = '0;
    unique case (opcode)
      op_b_vortex: begin
        // add support for new instructions based on funct3
        unique case (simt_f3_t'(funct3))
          simt_f3_tmc: begin
            tmc_en = id_ex.valid;
            tmc_mask = lane_mask_t'(op1);
          end
          simt_f3_wspawn: begin
            wspawn_en = id_ex.valid;
            wspawn_count = op1;
            wspawn_pc = op2;
          end
          simt_f3_join: begin
            if(id_ex.valid) begin
              join_en = '1;
            end
          end
          simt_f3_split: begin
            if(id_ex.valid) begin
              split_en = '1;
              for(int l = 0; l < NUM_LANES; l++) begin
                if(id_ex.active_mask[l]) begin
                  if(|rs1_vnew[l]) begin
                    then_mask[l] = '1;
                  end else begin
                    else_mask[l] = '1;
                  end
                end
              end
            end
          end
          simt_f3_bar: begin
          end
          default: begin
          end
        endcase
      end
      default: begin
      end
    endcase
  end

  always_comb begin
    ex_mem_next.pc = pc;
    ex_mem_next.next_pc = id_ex.next_pc;
    if ((opcode == op_b_br && |(cmp_en & id_ex.active_mask)) ||
        opcode == op_b_jal || opcode == op_b_jalr)
      ex_mem_next.next_pc = target_pc;
    ex_mem_next.instruction = inst;
    ex_mem_next.rs1_v = rs1_vnew;
    ex_mem_next.rs2_v = rs2_vnew;
    ex_mem_next.rs1_s = id_ex.rs1_s;
    ex_mem_next.rs2_s = id_ex.rs2_s;
    ex_mem_next.valid = id_ex.valid;
    ex_mem_next.rd_s = (opcode == op_b_store || opcode == op_b_br) ? 5'd0 : id_ex.rd_s;
    //execute signals
    ex_mem_next.wb_data = wb_data;
    ex_mem_next.regf_we = id_ex.regf_we;
    ex_mem_next.dmem_wmask = mem_wmask;
    ex_mem_next.dmem_rmask = mem_rmask;
    ex_mem_next.mem_addr = mem_addr;
    ex_mem_next.store_data = store_data;
    ex_mem_next.eff_addr = eff_addr;
    ex_mem_next.mem_check = |mem_check;
    ex_mem_next.cmp_en = cmp_en & id_ex.active_mask;
    ex_mem_next.opcode = opcode;
    ex_mem_next.active_mask = id_ex.active_mask;
    ex_mem_next.warp_id = id_ex.warp_id;
  end

endmodule : execute
