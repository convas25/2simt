module writeback
import rv32i_types::*;
(
    input  mem_wb_t mem_wb,
    output lane_word_t wb_data
);

assign wb_data = mem_wb.wb_data;
endmodule : writeback
