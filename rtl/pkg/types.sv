package rv32i_types;

    localparam int NUM_LANES = 4;
    localparam int NUM_WARPS = 4;
    localparam int WARP_ID_W = (NUM_WARPS > 1) ? $clog2(NUM_WARPS) : 1;
    // add new parameters for memory
    localparam int NUM_BANKS = 4;
    localparam int DATA_WIDTH = 32;
    localparam int MEM_SIZE_BYTES = 8192;
    localparam int WORDS_PER_BANK = MEM_SIZE_BYTES / (NUM_BANKS * (DATA_WIDTH / 8));
    localparam int ROW_WIDTH = $clog2(WORDS_PER_BANK);
    localparam int BANK_ID_WIDTH = $clog2(NUM_BANKS);
    localparam int LANE_ID_WIDTH = $clog2(NUM_LANES);
    localparam int BYTE_OFFSET_WIDTH = $clog2(DATA_WIDTH / 8);
    localparam int STACK_DEPTH = 4;

    typedef logic [WARP_ID_W-1:0] warp_id_t;
    typedef logic [NUM_LANES-1:0] lane_mask_t;
    typedef logic [NUM_LANES-1:0][3:0] lane_byte_mask_t;
    typedef logic [NUM_LANES-1:0][31:0] lane_word_t;
    typedef logic [NUM_BANKS-1:0][DATA_WIDTH-1:0] bank_word_t;
    typedef logic [NUM_BANKS-1:0][ROW_WIDTH-1:0] bank_row_t;
    typedef logic [NUM_BANKS-1:0][(DATA_WIDTH/8)-1:0] bank_byte_mask_t;

    typedef enum logic [6:0] {
        op_b_lui       = 7'b0110111, // load upper immediate (U type)
        op_b_auipc     = 7'b0010111, // add upper immediate PC (U type)
        op_b_jal       = 7'b1101111, // jump and link (J type)
        op_b_jalr      = 7'b1100111, // jump and link register (I type)
        op_b_br        = 7'b1100011, // branch (B type)
        op_b_load      = 7'b0000011, // load (I type)
        op_b_store     = 7'b0100011, // store (S type)
        op_b_imm       = 7'b0010011, // arith ops with register/immediate operands (I type)
        op_b_reg       = 7'b0110011,  // arith ops with register operands (R type)
        op_b_vortex    = 7'b0001011   // vortex opcode
    } rv32i_opcode;

    typedef enum logic [2:0] {
        arith_f3_add   = 3'b000, // check logic 30 for sub if op_reg op
        arith_f3_sll   = 3'b001,
        arith_f3_slt   = 3'b010,
        arith_f3_sltu  = 3'b011,
        arith_f3_xor   = 3'b100,
        arith_f3_sr    = 3'b101, // check logic 30 for logical/arithmetic
        arith_f3_or    = 3'b110,
        arith_f3_and   = 3'b111
    } arith_f3_t;

    typedef enum logic [1:0] {
        rs1_out = 2'b00,
        pc_out  = 2'b01,
        zero_out = 2'b10
    } alu_m1_sel_t;

    typedef enum logic {
        rs2_out = 1'b0,
        imm_out  = 1'b1
    } alu_m2_sel_t;

    typedef enum logic [2:0] {
        load_f3_lb     = 3'b000,
        load_f3_lh     = 3'b001,
        load_f3_lw     = 3'b010,
        load_f3_lbu    = 3'b100,
        load_f3_lhu    = 3'b101
    } load_f3_t;

    typedef enum logic [2:0] {
        store_f3_sb    = 3'b000,
        store_f3_sh    = 3'b001,
        store_f3_sw    = 3'b010
    } store_f3_t;

    typedef enum logic [2:0] {
        branch_f3_beq  = 3'b000,
        branch_f3_bne  = 3'b001,
        branch_f3_blt  = 3'b100,
        branch_f3_bge  = 3'b101,
        branch_f3_bltu = 3'b110,
        branch_f3_bgeu = 3'b111
    } branch_f3_t;

    typedef enum logic [2:0] {
        simt_f3_tmc    = 3'b000, // controls thread masks
        simt_f3_wspawn = 3'b001, // spawns an amount of threads 
        simt_f3_split  = 3'b010, // prepares for branch divergence
        simt_f3_join   = 3'b011, // reconverge divergent threads
        simt_f3_bar    = 3'b100, // synchronize warps
        simt_f3_wid    = 3'b101, // read warp id
        simt_f3_lid    = 3'b110 // read lane id
    } simt_f3_t;

    typedef enum logic [2:0] {
        alu_op_add     = 3'b000,
        alu_op_sll     = 3'b001,
        alu_op_sra     = 3'b010,
        alu_op_sub     = 3'b011,
        alu_op_xor     = 3'b100,
        alu_op_srl     = 3'b101,
        alu_op_or      = 3'b110,
        alu_op_and     = 3'b111
    } alu_ops;


    typedef struct packed {
            logic [31:0] instruction;
            logic [31:0] pc, next_pc;
            logic valid;
            //gpu signals
            warp_id_t warp_id;
            lane_mask_t active_mask;
        } if_id_t;

        typedef struct packed {
            logic [31:0] instruction;
            logic [31:0] pc, next_pc;
            logic valid;
            //decode signals
            logic [4:0] rs1_s, rs2_s, rd_s;
            logic [31:0] imm_val;
            alu_m1_sel_t alu_m1_sel;
            alu_m2_sel_t alu_m2_sel;
            logic regf_we;
            rv32i_opcode opcode;
            //gpu signals
            warp_id_t warp_id;
            lane_mask_t active_mask;
        } id_ex_t;

        typedef struct packed {
            logic [31:0] instruction;
            logic [31:0] pc, next_pc;
            logic valid;
            //decode signals
            logic [4:0] rs1_s, rs2_s, rd_s;
            // extend stuff to 4 lanes if not shared between lanes
            lane_word_t rs1_v, rs2_v;
            //execute signals
            lane_word_t wb_data, mem_addr, eff_addr;
            logic regf_we, mem_check;
            lane_byte_mask_t dmem_rmask, dmem_wmask;
            lane_word_t store_data;
            lane_mask_t cmp_en;
            rv32i_opcode opcode;
            //gpu signals
            warp_id_t warp_id;
            lane_mask_t active_mask;
        } ex_mem_t;

        typedef struct packed {
            logic [31:0] instruction;
            logic [31:0] pc, next_pc;
            logic valid;
            //decode signals
            logic [4:0] rs1_s, rs2_s, rd_s;
            lane_word_t rs1_v, rs2_v;
            //execute signals
            lane_word_t wb_data, mem_addr;
            logic regf_we;
            lane_byte_mask_t dmem_rmask, dmem_wmask;
            lane_word_t store_data, dmem_rdata;
            lane_word_t load_data;
            //gpu signals
            warp_id_t warp_id;
            lane_mask_t active_mask;
        } mem_wb_t;
    
        typedef struct packed {
            logic valid;
            logic stalled;
            logic [31:0] pc;
            lane_mask_t active_mask;
        } warp_state_t;

        typedef struct packed {
            lane_mask_t original_mask;
            lane_mask_t else_mask;
            logic [31:0] else_pc;
            logic else_pending;
        } div_stack_entry_t;
endpackage : rv32i_types
