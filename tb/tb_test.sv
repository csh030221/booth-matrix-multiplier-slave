`timescale 1ns / 1ps


module tb_top_matrixmultplier;
    //import top_pkg::*;
    logic       clk, rst_n;

    top_if      tb_if(.clk(clk));

    top_matrixmultplier dut(
        .clk(clk),
        .rst_n(rst_n),
        .slave_port(tb_if.slave)
    );

    logic signed [3:0] a3, a2, a1, a0;
    logic signed [3:0] b3, b2, b1, b0;

    initial begin
        clk = 1'b0;
        forever #12.5 clk = ~clk;
    end
    initial begin
        rst_n = 1'b0;
        tb_if.valid_in = 1'b0;
        tb_if.input_a = '0;
        tb_if.input_b = '0;
        tb_if.input_addr = '0;
        #20;
        rst_n = 1'b1;
        #20;

        @(posedge clk);
        tb_if.valid_in = 1'b1;
        tb_if.input_addr = 8'h01;
        a3 = -5;  // 4'b1011 (Hex: B)
        a2 =  3;  // 4'b0011 (Hex: 3)
        a1 = -1;  // 4'b1111 (Hex: F)
        a0 = -8;  // 4'b1000 (Hex: 8)

        b3 =  1;  // 4'b0001 (Hex: 1)
        b2 = -7;  // 4'b1001 (Hex: 9)
        b1 =  0;  // 4'b0000 (Hex: 0)
        b0 = -3;  // 4'b1101 (Hex: D)
        tb_if.input_a = {a3, a2, a1, a0};
        tb_if.input_b = {b3, b2, b1, b0};

        @(posedge clk);
        while (tb_if.busy) begin
            @(posedge clk);
        end
        
        tb_if.valid_in = 1'b0;

        wait (tb_if.valid_out == 1'b1);
        
        $display("========================================");
        $display("[Matrix Multiplication Result Success!]");
        $display("Output C Result Data: \n[%0d  %0d\n %0d  %0d]",
        $signed(tb_if.output_c[7:0]), $signed(tb_if.output_c[15:8]),
        $signed(tb_if.output_c[23:16]),$signed(tb_if.output_c[31:24]));
        $display("========================================");

        #50;
        $finish;
    end
    initial begin
        $dumpfile("./build/top_matrixmultplier_wave.vcd");
        $dumpvars(0, tb_top_matrixmultplier);
        $dumpvars(0, tb_top_matrixmultplier.dut);
        $dumpvars(0, tb_top_matrixmultplier.tb_if);
    end
endmodule
