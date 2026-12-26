module scratchpad_bram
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
    // infer bram for use with fpga
    for (genvar b = 0; b < NUM_BANKS; b++) begin : banks
        (* ram_style = "block" *)
        logic [DATA_WIDTH-1:0] mem [WORDS_PER_BANK];

        always_ff @(posedge clk) begin
            if (!rst && req_valid[b]) begin
                for (int j = 0; j < DATA_WIDTH / 8; j++) begin
                    if (wmask[b][j])
                        mem[row_addr[b]][8*j +: 8] <= wdata[b][8*j +: 8];
                end

                if (!(|wmask[b]))
                    rdata[b] <= mem[row_addr[b]];
            end
        end
    end
    always_ff @(posedge clk) begin
        if (rst)
            resp_valid <= '0;
        else
            resp_valid <= req_valid;
    end
endmodule : scratchpad_bram
