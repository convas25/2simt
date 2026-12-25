module warp_tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import warp_pkg::*;
    import uvm_pkg::*; // gain access to uvm classes
    `include "uvm_macros.svh" // preprocessor macros, used for component reg, reporting, etc.
    logic clk;
    // 100 MHz clk
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end
    // instantiate interface
    warp_if warp_interface (
        .clk(clk)
    );
    // instantiate dut
    warp_control dut(
        .clk(warp_interface.clk),
        .rst(warp_interface.rst),
        .accept(warp_interface.accept),
        .completed(warp_interface.completed),
        .completed_warp_id(warp_interface.completed_warp_id),
        .next_pc(warp_interface.next_pc),
        .selected_warp_state(warp_interface.selected_warp_state),
        .selected_warp_id(warp_interface.selected_warp_id),
        .selected_warp_ready(warp_interface.selected_warp_ready),
        .wspawn_count(warp_interface.wspawn_count),
        .wspawn_pc(warp_interface.wspawn_pc),
        .wspawn_en(warp_interface.wspawn_en),
        .tmc_en(warp_interface.tmc_en),
        .tmc_mask(warp_interface.tmc_mask)
    );
    // Virtual interface: holds a reference to an actual interface
    // syntax: virtual warp_if vif;
    // UVM config db: Used to give classes a reference to the interface
    // stores and retrieves config info using types names and hierarchical paths
    // uses set() and get() to store and retrieve config values
    // syntax: uvm_config_db#(TYPE)::set(CONTEXT, PATH, KEY, VALUE);
    initial begin
        uvm_config_db#(virtual warp_if)::set(null, "*", "vif", warp_interface);
        run_test();
    end
endmodule