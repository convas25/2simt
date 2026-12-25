module lsu
import rv32i_types::*;
(
    // pipeline facing ports
    input logic clk, rst,
    input ex_mem_t ex_mem,
    output logic done, 
    output lane_word_t load_data,
    // scratchpad facing ports
    input bank_word_t rdata,
    input logic [NUM_BANKS-1:0] resp_valid,
    output logic [NUM_BANKS-1:0] req_valid,
    output bank_row_t row_addr,
    output bank_byte_mask_t wmask,
    output bank_word_t wdata
);
    logic [BANK_ID_WIDTH-1:0] lane_bank [NUM_LANES];
    logic [LANE_ID_WIDTH-1:0] bank_winner [NUM_BANKS];
    logic [ROW_WIDTH-1:0] lane_row [NUM_LANES];
    logic [2:0] funct3;
    logic [31:0] inst;
    assign inst = ex_mem.instruction;
    assign funct3 = inst[14:12];
    // LSU must:
    // determine which bank each lane needs
    // resolve conflicts between lanes
    // send requests to the scratch pad
    // route returned data back to the correct lanes
    // signal when instruction has been completed
    /*
    address breakdown:
    31-13: upper bits
    12-4: bank row
    3-2: bank ID
    1-0: byte offset
    */
    /*
    1. incoming ex/mem req
    2. request tracking pending mask
    3. address decoding bank id and row index
    4. arbitrate between banks
    5. request routing into scratch pad
    6. get result from scratchpad
    rough idea of how stuff needs to happen in this module
    */
    always_comb begin
        for(int i = 0; i < NUM_LANES; i++) begin
            lane_bank[i] = ex_mem.mem_addr[i][3:2];
            lane_row[i] = ex_mem.mem_addr[i][12:4];
        end
    end
    // will use a 2d fixed priority arbiter to decide what lane to service
    lane_mask_t req [NUM_BANKS];
    lane_mask_t gnt [NUM_BANKS];
    lane_mask_t higher_pri_req [NUM_BANKS];
    lane_mask_t pending_mask;
    for(genvar b = 0; b < NUM_BANKS; b++) begin : gen_bank
    // for bank b, we first initialize req matrix 
        for(genvar l = 0; l < NUM_LANES; l++) begin : gen_req
            assign req[b][l] = pending_mask[l] & (lane_bank[l] == b);
        end
        assign higher_pri_req[b][0] = 1'b0; // lane 0 has highest priority
        for(genvar l = 0; l < NUM_LANES - 1; l++) begin : gen_mask
            assign higher_pri_req[b][l+1] = higher_pri_req[b][l] | req[b][l];
        end
        assign gnt[b] = req[b] & ~higher_pri_req[b];
    end
    always_comb begin
        for(int unsigned b = 0; b < NUM_BANKS; b++) begin
            bank_winner[b] = '0;
            for(int unsigned l = 0; l < NUM_LANES; l++) begin
                if(gnt[b][l]) begin
                    bank_winner[b] = LANE_ID_WIDTH'(l);
                end
            end
            row_addr[b] = '0;
            wdata[b] = '0;
            wmask[b] = '0;
            if(|gnt[b]) begin
                row_addr[b] = lane_row[bank_winner[b]];
                wdata[b] = ex_mem.store_data[bank_winner[b]];
                wmask[b] = ex_mem.dmem_wmask[bank_winner[b]];
            end
        end
    end
    // state machine to handle requests
    typedef enum logic [1:0]{
        IDLE, ISSUE, WAIT, DONE
    } state_t;
    // IDLE: accept mem inst and init pending_mask
    // ISSUE: assert scratchpad reqs, save winners, clear issued lanes from pending_mask
    // WAIT: collect scratchpad responses and decide if another round is necessary
    // DONE: assert completion, allow advance of pipeline
    state_t state, next_state;
    lane_mask_t grant_mask;
    logic [NUM_BANKS-1:0] bank_reqs;
    logic [LANE_ID_WIDTH-1:0] bank_winner_reg [NUM_BANKS];
    lane_word_t res_buf;
    always_comb begin
        next_state = state;
        req_valid = '0;
        done = '0;
        grant_mask = '0;
        unique case(state)
            IDLE: begin
                if(ex_mem.valid && ex_mem.mem_check) begin
                    next_state = ISSUE;
                end else begin
                    next_state = IDLE;
                end
            end
            ISSUE: begin
                for(int unsigned b = 0; b < NUM_BANKS; b++) begin
                    req_valid[b] = |gnt[b];
                    grant_mask = grant_mask | gnt[b];
                end
                next_state = WAIT;
            end
            WAIT: begin
                if(((resp_valid & bank_reqs) == bank_reqs)) begin
                    if(|pending_mask) begin
                        next_state = ISSUE;
                    end else begin
                        next_state = DONE;
                    end
                end
            end
            DONE: begin
                done = 1;
                next_state = IDLE;
            end
            default: begin
                next_state = state;
                req_valid = '0;
                done = '0;
            end
        endcase
    end
    always_ff @(posedge clk) begin
        if(rst) begin
            state <= IDLE;
            pending_mask <= '0;
            bank_reqs <= '0;
            for(int unsigned b = 0; b < NUM_BANKS; b++) begin
                bank_winner_reg[b] <= '0;
            end
            res_buf <= '0;
        end else begin
            state <= next_state;
            unique case(state)
                IDLE: begin
                  if(ex_mem.valid && ex_mem.mem_check) begin
                    pending_mask <= ex_mem.active_mask;
                    res_buf <= '0;
                    bank_reqs <= '0;
                  end
                end
                ISSUE: begin
                    pending_mask <= pending_mask & ~grant_mask;
                    bank_reqs <= req_valid;
                    bank_winner_reg <= bank_winner;
                end
                WAIT: begin
                    for(int unsigned b = 0; b < NUM_BANKS; b++) begin
                        if(bank_reqs[b]) begin
                            if(resp_valid[b]) begin
                                if(ex_mem.opcode == op_b_load) begin
                                    unique case (load_f3_t'(funct3))
                                        load_f3_lb : res_buf[bank_winner_reg[b]] <= {{24{rdata[b][7+8*ex_mem.eff_addr[bank_winner_reg[b]][1:0]]}}, rdata[b][8*ex_mem.eff_addr[bank_winner_reg[b]][1:0] +: 8]};
                                        load_f3_lbu: res_buf[bank_winner_reg[b]] <= {{24{1'b0}}, rdata[b][8 *ex_mem.eff_addr[bank_winner_reg[b]][1:0] +: 8 ]};
                                        load_f3_lh : res_buf[bank_winner_reg[b]] <= {{16{rdata[b][15+16*ex_mem.eff_addr[bank_winner_reg[b]][1]]}}, rdata[b][16*ex_mem.eff_addr[bank_winner_reg[b]][1] +: 16]};
                                        load_f3_lhu: res_buf[bank_winner_reg[b]] <= {{16{1'b0}}, rdata[b][16*ex_mem.eff_addr[bank_winner_reg[b]][1] +: 16]};
                                        load_f3_lw : res_buf[bank_winner_reg[b]] <= rdata[b];
                                        default    : res_buf[bank_winner_reg[b]] <= '0;
                                    endcase
                                end
                            end
                        end
                    end
                end
                DONE: begin
                    
                end
                default: begin
                    
                end
            endcase
        end
    end
    assign load_data = res_buf;
endmodule