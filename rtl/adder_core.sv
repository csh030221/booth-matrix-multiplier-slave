module adder_core (
    a, b, cin, sum
);
    
    input  top_pkg::output_bus_t    a;
    input  top_pkg::output_bus_t    b;
    input  logic             cin;
    output top_pkg::output_bus_t    sum;
    //output logic       cout;

    assign sum = a + b + cin;
endmodule