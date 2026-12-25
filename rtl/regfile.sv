module regfile
import rv32i_types::*;
(
    input   logic           clk,
    input   logic           rst,
    input   logic           regf_we,
    input   logic           global_stall,
    input   logic   [4:0]   rs1_s, rs2_s, rd_s,
    output lane_word_t rs1_v, rs2_v,
    input lane_word_t rd_v,
    input warp_id_t r_wid, w_wid,
    input lane_mask_t w_mask
);
// i now need 4 sets of 4 lanes of 32 32-bit registers, ill index that as such
// data[warp_id][lane_id][register_number]
    logic [31:0] data [NUM_WARPS][NUM_LANES][32];

    always_ff @(posedge clk) begin
        if (rst) begin
            // for each warp, for each lane, for each reg, initialize to 0
            for(integer w = 0; w < NUM_WARPS; w++) begin
                for(integer l = 0; l < NUM_LANES; l++) begin
                    for (integer i = 0; i < 32; i++) begin
                        data[w][l][i] <= '0;
                    end
                end
            end
        end else if (regf_we && (rd_s != 5'd0)) begin
            for(integer l = 0; l < NUM_LANES; l++) begin
                if(w_mask[l]) begin
                    data[w_wid][l][rd_s] <= rd_v[l];
                end
            end
        end
    end 

    always_ff @(posedge clk) begin
        if (rst) begin
            rs1_v <= 'x;
            rs2_v <= 'x;
        end else if(~global_stall) begin
            for(integer l = 0; l < NUM_LANES; l++) begin
                if((rs1_s == rd_s) && (rs1_s != 5'd0) && (r_wid == w_wid) && regf_we && w_mask[l]) begin
                    rs1_v[l] <= rd_v[l];
                end else begin
                    rs1_v[l] <= (rs1_s != 5'd0) ? data[r_wid][l][rs1_s] : '0;
                end
                if((rs2_s == rd_s) && (rs2_s != 5'd0) && (r_wid == w_wid) && regf_we && w_mask[l]) begin
                    rs2_v[l] <= rd_v[l];
                end else begin
                    rs2_v[l] <= (rs2_s != 5'd0) ? data[r_wid][l][rs2_s] : '0; 
                end
            end
        end 
    end
endmodule : regfile
