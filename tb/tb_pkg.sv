`timescale 1ns/1ps

package tb_pkg;
    import top_pkg::*;

    // Plain SystemVerilog classes; no UVM library is required.
    // Packed order, low bits first: A11, A12, A21, A22 (likewise B and C).
    class transaction;
        input_reg_t      input_a;
        input_reg_t      input_b;
        addr_t           input_addr;
        string           name;

        function new(string name = "random");
            this.name = name;
        endfunction


        function int signed a_at(int unsigned row, int unsigned col);
            return int'($signed(input_a[INPUT_WIDTH*(2*row+col) +: INPUT_WIDTH]));
        endfunction

        function int signed b_at(int unsigned row, int unsigned col);
            return int'($signed(input_b[INPUT_WIDTH*(2*row+col) +: INPUT_WIDTH]));
        endfunction

        function void custom_randomize();
            input_a    = input_reg_t'($urandom());
            input_b    = input_reg_t'($urandom());
            input_addr = addr_t'($urandom());
        endfunction

        function void set_matrices(
            int a11, int a12, int a21, int a22,
            int b11, int b12, int b21, int b22,
            int unsigned address
        );
            if (a11 < -8 || a11 > 7 || a12 < -8 || a12 > 7 ||
                a21 < -8 || a21 > 7 || a22 < -8 || a22 > 7 ||
                b11 < -8 || b11 > 7 || b12 < -8 || b12 > 7 ||
                b21 < -8 || b21 > 7 || b22 < -8 || b22 > 7 ||
                address > 15)
                $fatal(1, "Directed input is outside the 4-bit specification");

            input_a = {input_bus_t'(a22), input_bus_t'(a21),
                       input_bus_t'(a12), input_bus_t'(a11)};
            input_b = {input_bus_t'(b22), input_bus_t'(b21),
                       input_bus_t'(b12), input_bus_t'(b11)};
            input_addr = addr_t'(address);
        endfunction
    endclass

    class driver;
        // master modport does NOT export cb_master in the supplied top_if.
        // Use the full virtual interface; do not modify the RTL interface.
        virtual top_if vif;
        int unsigned timeout_cycles;

        function new(virtual top_if vif, int unsigned timeout_cycles = 256);
            if (vif == null) $fatal(1, "driver received a null interface");
            this.vif = vif;
            this.timeout_cycles = timeout_cycles;
        endfunction

        task clear_bus();
            @(vif.cb_master);
            vif.cb_master.input_a    <= '0;
            vif.cb_master.input_b    <= '0;
            vif.cb_master.input_addr <= '0;
            vif.cb_master.valid_in   <= 1'b0;
        endtask

        task wait_idle();
            for (int unsigned cycle = 0; cycle < timeout_cycles; cycle++) begin
                @(vif.cb_master);
                // Also consume the previous completion pulse before reuse.
                if (vif.cb_master.busy === 1'b0 &&
                    vif.cb_master.valid_out === 1'b0)
                    return;
            end
            $fatal(1, "Timeout waiting for idle (busy=%b valid_out=%b)",
                   vif.cb_master.busy, vif.cb_master.valid_out);
        endtask

        // One outstanding complete matrix request at a time.
        // This task also collects the response; no separate monitor is needed.
        task drive(
            transaction tx,
            output output_reg_t actual_c,
            output addr_t actual_addr
        );
            if (tx == null) $fatal(1, "driver received a null transaction");
            wait_idle();

            // At edge N, schedule inputs for N+0.5ns (interface output skew).
            // The DUT accepts them at edge N+1, not at edge N.
            vif.cb_master.input_a    <= tx.input_a;
            vif.cb_master.input_b    <= tx.input_b;
            vif.cb_master.input_addr <= tx.input_addr;
            vif.cb_master.valid_in   <= 1'b1;

            @(vif.cb_master);
            // Keep valid high across exactly one DUT sampling edge.
            vif.cb_master.valid_in <= 1'b0;
            // Keep data/address stable until completion.

            for (int unsigned cycle = 0; cycle < timeout_cycles; cycle++) begin
                @(vif.cb_master);
                if (vif.cb_master.valid_out === 1'b1) begin
                    actual_c    = vif.cb_master.output_c;
                    actual_addr = vif.cb_master.output_addr;
                    if (vif.cb_master.busy !== 1'b0)
                        $fatal(1, "Completion while busy is not 0: '%s'", tx.name);
                    return;
                end
            end
            $fatal(1, "Response timeout after %0d clocks: '%s', A=%h B=%h addr=%h",
                   timeout_cycles, tx.name, tx.input_a, tx.input_b, tx.input_addr);
        endtask

        task expect_quiet(int unsigned clocks = 3);
            repeat (clocks) begin
                @(vif.cb_master);
                if (vif.cb_master.valid_out !== 1'b0 ||
                    vif.cb_master.busy !== 1'b0)
                    $fatal(1, "Unexpected completion or busy with no pending request");
            end
        endtask
    endclass

    class scoreboard;
        int unsigned match_count;
        int unsigned error_count;
        int unsigned predicted_count;
        bit verbose;
        bit [15:0] address_seen;
        bit saw_negative, saw_zero, saw_positive, saw_minimum;

        local bit pending;
        local output_reg_t expected_c;
        local addr_t expected_addr;
        local input_reg_t saved_a, saved_b;
        local string saved_name;

        function new(bit verbose = 0);
            this.verbose = verbose;
            match_count = 0;
            error_count = 0;
            predicted_count = 0;
            pending = 0;
            address_seen = '0;
            saw_negative = 0;
            saw_zero = 0;
            saw_positive = 0;
            saw_minimum = 0;
        endfunction

        function void predict_sample(transaction tx);
            int signed av, bv, dot;
            if (tx == null) $fatal(1, "scoreboard received a null transaction");
            if (pending) $fatal(1, "Previous scoreboard result was not checked");
            if ($isunknown({tx.input_a, tx.input_b, tx.input_addr}))
                $fatal(1, "Input transaction contains X/Z");

            expected_c = '0;
            for (int row = 0; row < 2; row++) begin
                for (int col = 0; col < 2; col++) begin
                    dot = 0;
                    for (int k = 0; k < 2; k++) begin
                        av = int'($signed(tx.input_a[INPUT_WIDTH*(2*row+k) +: INPUT_WIDTH]));
                        bv = int'($signed(tx.input_b[INPUT_WIDTH*(2*k+col) +: INPUT_WIDTH]));
                        dot += av*bv;  // independent, wide software reference
                    end
                    if (dot == 128) begin
                        dot = 127;
                    end
                    expected_c[OUTPUT_WIDTH*(2*row+col) +: OUTPUT_WIDTH] = output_bus_t'(dot);
                end
            end
            expected_addr = tx.input_addr;
            saved_a = tx.input_a;
            saved_b = tx.input_b;
            saved_name = tx.name;
            pending = 1;
            predicted_count++;
            address_seen[tx.input_addr] = 1;
            for (int i = 0; i < 4; i++) begin
                av = int'($signed(tx.input_a[INPUT_WIDTH*i +: INPUT_WIDTH]));
                bv = int'($signed(tx.input_b[INPUT_WIDTH*i +: INPUT_WIDTH]));
                if (av < 0 || bv < 0) saw_negative = 1;
                if (av == 0 || bv == 0) saw_zero = 1;
                if (av > 0 || bv > 0) saw_positive = 1;
                if (av == -8 || bv == -8) saw_minimum = 1;
            end
        endfunction

        function void check_result(output_reg_t actual_c, addr_t actual_addr);
            output_bus_t expected_elem, actual_elem;
            if (!pending) $fatal(1, "Response has no predicted transaction");
            // Case inequality catches unknown bits instead of silently passing.
            if (actual_c !== expected_c || actual_addr !== expected_addr) begin
                error_count++;
                $display("[FAIL] #%0d %s A=%h B=%h", predicted_count, saved_name, saved_a, saved_b);
                $display("       C expected=%h actual=%h; addr expected=%h actual=%h",
                         expected_c, actual_c, expected_addr, actual_addr);
                for (int i = 0; i < 4; i++) begin
                    expected_elem = expected_c[OUTPUT_WIDTH*i +: OUTPUT_WIDTH];
                    actual_elem = actual_c[OUTPUT_WIDTH*i +: OUTPUT_WIDTH];
                    $display("       C%0d%0d expected=%0d actual=%0d",
                             i/2+1, i%2+1,
                             int'(expected_elem), int'(actual_elem));
                end
            end else begin
                match_count++;
                if (verbose)
                    $display("[PASS] #%0d %s C=%h addr=%h", predicted_count,
                             saved_name, actual_c, actual_addr);
            end
            pending = 0;
        endfunction

        function void report(int unsigned expected_count);
            $display("==================================================");
            $display("MATRIX TEST REPORT: expected=%0d predicted=%0d checked=%0d",
                     expected_count, predicted_count, match_count+error_count);
            $display("matches=%0d errors=%0d address_mask=%h", match_count, error_count, address_seen);
            $display("sign coverage: negative=%b zero=%b positive=%b minimum(-8)=%b",
                     saw_negative, saw_zero, saw_positive, saw_minimum);
            $display("==================================================");
            if (pending || expected_count == 0 || predicted_count != expected_count ||
                match_count+error_count != expected_count || error_count != 0 ||
                address_seen != 16'hffff ||
                !(saw_negative && saw_zero && saw_positive && saw_minimum))
                $fatal(1, "MATRIX_TB_FAIL: incomplete coverage, missing response, or mismatch");
            $display("MATRIX_TB_PASS: all %0d matrix transactions matched", match_count);
        endfunction
    endclass
endpackage
