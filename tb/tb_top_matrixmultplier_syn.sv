module tb_top_matrixmultplier_syn;
    timeunit 1ns;
    timeprecision 1fs;

    import top_pkg::*;
    import tb_pkg::*;

    localparam realtime CLK_PERIOD_NS = 1000.0 / 62.5;
    localparam int DIRECTED_COUNT = 12;
    logic clk;
    logic rst_n;

    initial clk = 1'b0;
    always #(CLK_PERIOD_NS/2.0) clk = ~clk;

    top_if tb_if(clk);
    top_matrixmultplier dut(
        .clk                   (clk),
        .rst_n                 (rst_n),
        .slave_port_input_a    (tb_if.input_a),
        .slave_port_input_b    (tb_if.input_b),
        .slave_port_input_addr (tb_if.input_addr),
        .slave_port_valid_in   (tb_if.valid_in),
        .slave_port_output_c   (tb_if.output_c),
        .slave_port_output_addr(tb_if.output_addr),
        .slave_port_busy       (tb_if.busy),
        .slave_port_valid_out  (tb_if.valid_out)
    );

    driver drv;
    transaction tx;
    scoreboard scb;
    int n_random;
    int timeout_arg;
    int unsigned total_tests;
    bit verbose;

    task automatic run_one(transaction item);
        output_reg_t actual_c;
        addr_t actual_addr;
        scb.predict_sample(item);
        drv.drive(item, actual_c, actual_addr);
        scb.check_result(actual_c, actual_addr);
        total_tests++;
    endtask

    task automatic directed(
        string name,
        int a11, int a12, int a21, int a22,
        int b11, int b12, int b21, int b22,
        int unsigned address
    );
        transaction item;
        item = new(name);
        item.set_matrices(a11, a12, a21, a22, b11, b12, b21, b22, address);
        run_one(item);
    endtask

    initial begin : test_sequence
        n_random = 1000;
        timeout_arg = 256;
        total_tests = 0;
        verbose = $test$plusargs("VERBOSE");
        void'($value$plusargs("N_RANDOM=%d", n_random));
        void'($value$plusargs("TIMEOUT_CYCLES=%d", timeout_arg));
        if (n_random < 0 || timeout_arg < 16)
            $fatal(1, "Invalid N_RANDOM or TIMEOUT_CYCLES argument");
        if (INPUT_WIDTH != 4 || OUTPUT_WIDTH != 8 || ADDR_WIDTH != 4 ||
            $bits(input_reg_t) != 16 || $bits(output_reg_t) != 32)
            $fatal(1, "This testbench targets 2x2 signed-4-bit input, signed-8-bit output");

        rst_n = 1'b0;
        drv = new(tb_if, timeout_arg);
        scb = new(verbose);
        drv.clear_bus();
        repeat (4) @(tb_if.cb_master);
        // Deassert reset away from the DUT's positive sampling edge.
        @(negedge clk);
        rst_n = 1'b1;

        @(tb_if.cb_master);
        drv.expect_quiet(2);

        $display("2x2 MATRIX TB: 62.5 MHz, period=%0.8f ns, random=%0d",
                 CLK_PERIOD_NS, n_random);


        directed("zero_A",          0, 0, 0, 0,    -8, 7, -3, 2,  0);
        directed("zero_B",          7,-8,-1, 0,     0, 0,  0, 0,  1);
        directed("left_identity",   1, 0, 0, 1,    -8, 7, -3, 2,  2);
        directed("right_identity", -8, 7,-3, 2,     1, 0,  0, 1,  3);
        directed("all_one",         1, 1, 1, 1,     1, 1,  1, 1,  4);
        directed("all_minus_one",  -1,-1,-1,-1,    -1,-1, -1,-1,  5);
        directed("max_positive",    7, 7, 7, 7,     7, 7,  7, 7,  6);
        directed("minimum_x_one",  -8,-8,-8,-8,     1, 1,  1, 1,  7);
        directed("minimum_squared",-8, 0, 0,-8,    -8, 0,  0,-8,  8);
        directed("cancellation",   -8,-8,-8,-8,    -8, 7,  7,-8,  9);
        directed("mixed_sign",      1,-2,-3, 4,    -5, 6,  7,-1, 10);

        directed("overflow",       -8,-8,-8,-8,    -8,-8, -8,-8, 11);

        // Every signed 4x4-bit scalar multiply, embedded in a valid matrix.
        // Includes all 16 addresses and -8 * -8 without accumulation overflow.
        for (int a = -8; a <= 7; a++) begin
            for (int b = -8; b <= 7; b++) begin
                directed($sformatf("scalar_%0d_x_%0d", a, b),
                         a, 0, 0, 0, b, 0, 0, 0, ((a+8)*16+(b+8)) & 15);
            end
        end

        repeat (n_random) begin
            tx = new($sformatf("random_%0d", total_tests-DIRECTED_COUNT-256));
            tx.custom_randomize();
            run_one(tx);
        end

        drv.expect_quiet(3);
        drv.clear_bus();
        scb.report(DIRECTED_COUNT + 256 + n_random);
        $finish;
    end

    initial begin
        $dumpfile("./build/top_matrixmultplier_wave_syn.vcd");
        $dumpvars(0, tb_top_matrixmultplier_syn);
        $dumpvars(0, tb_top_matrixmultplier_syn.dut);
        $dumpvars(0, tb_top_matrixmultplier_syn.tb_if);
    end

    // Independent wall-clock-in-simulation watchdog, even if a task gets stuck.
    initial begin : watchdog
        int random_count;
        int limit_cycles;
        real budget_ns;
        random_count = 1000;
        limit_cycles = 256;
        void'($value$plusargs("N_RANDOM=%d", random_count));
        void'($value$plusargs("TIMEOUT_CYCLES=%d", limit_cycles));
        budget_ns = (real'(random_count) + DIRECTED_COUNT + 256 + 10)
                  * (2.0*limit_cycles + 20.0) * CLK_PERIOD_NS;
        #(budget_ns);
        $fatal(1, "MATRIX_TB_FAIL: global watchdog expired");
    end
endmodule
