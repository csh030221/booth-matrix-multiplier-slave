module top_matrixmultplier (
    input logic         clk, rst_n,
    top_if.slave        slave_port
);
    mac_if hub ();
    
    regfile REG (
        .clk(clk),
        .rst_n(rst_n),
        .top_slave(slave_port),
        .mac_master(hub.master)
    );

    slave_core CORE (
        .clk(clk),
        .rst_n(rst_n),
        .mac_slave_if(hub.slave)
    );
endmodule