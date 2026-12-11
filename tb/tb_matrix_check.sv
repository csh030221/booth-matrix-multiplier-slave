`timescale 1ns/1ps

module tb_matrix_check;
    bit clk;
    logic rst_n;
    top_if bus(clk);
    top_matrixmultplier dut(.clk(clk), .rst_n(rst_n), .slave_port(bus.slave));
    always #8 clk = ~clk;

    int checked = 0;

    function automatic int signed element(input logic [15:0] matrix, input int index);
        return $signed(matrix[4*index +: 4]);
    endfunction

    function automatic logic [31:0] reference_product(input logic [15:0] a, b);
        logic [31:0] result;
        int sum;
        for (int row = 0; row < 2; row++) begin
            for (int col = 0; col < 2; col++) begin
                sum = element(a, 2*row) * element(b, col)
                    + element(a, 2*row+1) * element(b, col+2);
                result[8*(2*row+col) +: 8] = (sum == 128) ? 8'h7f : sum[7:0];
            end
        end
        return result;
    endfunction

    task automatic check_matrix(input logic [15:0] a, b, input logic [3:0] addr);
        logic [31:0] expected;
        int cycles;
        expected = reference_product(a, b);
        // Change and sample the bus between active clock edges.
        @(negedge clk);
        if (bus.busy !== 1'b0) $fatal(1, "Slave did not return to idle");
        bus.input_a = a;
        bus.input_b = b;
        bus.input_addr = addr;
        bus.valid_in = 1;
        @(negedge clk);
        if (bus.busy !== 1'b1) $fatal(1, "Request was not accepted");
        bus.valid_in = 0;
        bus.input_a = '0;
        bus.input_b = '0;
        bus.input_addr = '0;
        cycles = 0;
        while (bus.valid_out !== 1'b1 && cycles < 100) begin
            @(negedge clk);
            cycles++;
        end
        if (bus.valid_out !== 1'b1) $fatal(1, "Response timed out");
        if (bus.output_c !== expected || bus.output_addr !== addr || bus.busy !== 1'b0)
            $fatal(1, "A=%h B=%h: expected C=%h addr=%h; got C=%h addr=%h busy=%b",
                   a, b, expected, addr, bus.output_c, bus.output_addr, bus.busy);
        checked++;
    endtask

    initial begin
        rst_n = 0;
        bus.valid_in = 0;
        bus.input_a = '0;
        bus.input_b = '0;
        bus.input_addr = '0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        check_matrix(16'hb3f8, 16'h190d, 4'h1); // Original team example
        check_matrix(16'h8888, 16'h8888, 4'hf); // Each +128 result saturates to +127
        for (int a = -8; a <= 7; a++) begin
            for (int b = -8; b <= 7; b++) begin
                // Sweep every scalar operand pair in C11 with a zero second term.
                // The other lanes exercise two-term products and row/column ordering.
                check_matrix({4'h2, 4'hf, 4'h0, a[3:0]},
                             {4'h8, 4'h3, 4'h7, b[3:0]}, b[3:0]);
            end
        end
        $display("PASS: %0d matrix products and return addresses matched", checked);
        $finish;
    end
endmodule
