// UVM test: highest level component responsible for configuring and controlling
// a verification scenario, will eventually have multiple different tests

/* General Syntax:

class class_name extends parent_class;
endclass

*/

// Factory: system that can create registered objects and components
// Factory registration syntax: `uvm_component_utils(class_name)
// Simulation argument: +UVM_TESTNAME=warp_test
// Constructors: a way for a class to initialize itself
// Syntax:
/*
function new(string name, uvm_component parent);
    super.new(name, parent);
endfunction
new: constructor
name: instance name
parent: component that owns this component
super: immediate parent class
super.new() calls parent class constructor
*/
// Phases: UVM calls these methods
// Build Phase: function void build_phase(uvm_phase phase);
// Retrieve config info, create child components, intialize verif env settings
class warp_test extends uvm_test;
    `uvm_component_utils(warp_test)
    virtual warp_if vif;
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    bit res;
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        res = uvm_config_db#(virtual warp_if)::get(this, "", "vif", vif);
        if(res == 0) begin
            `uvm_fatal("NOVIF", "failed to retrieve warp vif")
        end else begin
            `uvm_info("WARP_TEST", "successfully retrieved warp vif", UVM_LOW)
        end
    endfunction
endclass
