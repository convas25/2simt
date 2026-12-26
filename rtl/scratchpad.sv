module scratchpad
import rv32i_types::*;
(
    input logic clk, rst,
    input logic [NUM_BANKS-1:0] req_valid,
    input bank_row_t row_addr,
    input bank_word_t wdata,
    input bank_byte_mask_t wmask,
    output bank_word_t rdata,
    output logic [NUM_BANKS-1:0] resp_valid
);
    // gonna need to declare a memory array similar to register file
    // 512 rows, 4 banks, each row has 4 32 bit slots
    logic [DATA_WIDTH-1:0] mem [NUM_BANKS][WORDS_PER_BANK];
    // if req_valid[bank] = 0, wmask = X and op is idle
    // if req_valid[bank] = 1:
    // wmask[bank] = 0000, read
    // wmask[bank] = 1111, write whole word
    // wmask[bank] = 0011, write lower hw
    // wmask[bank] = 0100, write byte 2
    // self explanatory from there, all four banks
    // can perform different operations simultaneously
    always_ff@(posedge clk) begin
        if(rst) begin
            resp_valid <= '0;
        end else begin
            // for each bank i;
            for(int unsigned i = 0; i < NUM_BANKS; i++) begin
                resp_valid[i] <= req_valid[i];
                if(req_valid[i]) begin
                    if(|wmask[i]) begin
                        // for each byte j:
                        for(int unsigned j = 0; j < (DATA_WIDTH / 8); j++) begin
                            if(wmask[i][j]) begin
                                // write byte j of wdata[i] into byte j of mem[i][row_addr[i]]
                                mem[i][row_addr[i]][8*j +: 8] <= wdata[i][8*j +: 8];
                            end
                        end
                    end else begin
                        rdata[i] <= mem[i][row_addr[i]];
                    end
                end
            end
        end
    end
endmodule
