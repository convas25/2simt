module lsu
import rv32i_types::*;
(

);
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
endmodule