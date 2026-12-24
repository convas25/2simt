module regfile
import rv32i_types::*;
(
    input   logic           clk,
    input   logic           rst,
    input   logic           regf_we,
    input   logic           global_stall,
    input   logic   [31:0]  rd_v,
    input   logic   [4:0]   rs1_s, rs2_s, rd_s,
    output  logic   [31:0]  rs1_v, rs2_v,
    input warp_id_t r_wid, w_wid
);
// i now need 4 sets of 32 32-bit registers, ill index that as so
// data[warp_id][lane_id][register_number]
// will need 4 lanes each in the final design
    logic [31:0] data [NUM_WARPS][32];

    always_ff @(posedge clk) begin
        if (rst) begin
            for(integer w = 0; w < NUM_WARPS; w++) begin
                for (integer i = 0; i < 32; i++) begin
                    data[w][i] <= '0;
                end
            end
        end else if (regf_we && (rd_s != 5'd0)) begin
            data[w_wid][rd_s] <= rd_v;
        end
    end 

    always_ff @(posedge clk) begin
        if (rst) begin
            rs1_v <= 'x;
            rs2_v <= 'x;
        end else if(~global_stall) begin
            if((rs1_s == rd_s) && (rs1_s != 5'd0) && (r_wid == w_wid) && regf_we) begin
                rs1_v <= rd_v;
            end else begin
                rs1_v <= (rs1_s != 5'd0) ? data[r_wid][rs1_s] : '0;
            end
            
            if((rs2_s == rd_s) && (rs2_s != 5'd0) && (r_wid == w_wid) && regf_we) begin
                rs2_v <= rd_v;
            end else begin
                rs2_v <= (rs2_s != 5'd0) ? data[r_wid][rs2_s] : '0;
            end
        end 
    end
endmodule : regfile
