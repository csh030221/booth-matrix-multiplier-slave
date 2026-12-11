interface top_if
`ifndef SYNTHESIS
(input bit clk)
`endif
;
`ifndef SYNTHESIS
    timeunit 1ns;
    timeprecision 1ps;
`endif
    import top_pkg::*;
    input_reg_t         input_a;
    input_reg_t         input_b;
    output_reg_t        output_c;
    addr_t              input_addr;
    addr_t              output_addr;
    logic               busy;
    logic               valid_in;
    logic               valid_out;

    modport slave (
        input input_a, input_b, input_addr, valid_in,
        output output_c, output_addr, busy, valid_out
        );

    modport master (
        output input_a, input_b, input_addr, valid_in,
        input output_c, output_addr, busy, valid_out
        );

`ifndef SYNTHESIS
    clocking cb_master @(posedge clk);
        default input #5ns output #0.5ns;
        output input_a, input_b, input_addr, valid_in;
        input output_c, output_addr, busy, valid_out;
    endclocking  
`endif

endinterface
