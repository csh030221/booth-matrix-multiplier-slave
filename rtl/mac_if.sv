interface mac_if;
    import top_pkg::*;

    input_bus_t       a_in, b_in;
    output_bus_t      c_out;  
    logic             valid_in;
    logic             valid_out;
    logic             busy;             

    modport slave (
        input a_in, b_in, valid_in,
        output c_out, valid_out, busy
        );

    modport master (
        output a_in, b_in, valid_in,
        input c_out, valid_out, busy
        );

endinterface