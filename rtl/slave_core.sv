module slave_core (
    input  logic                   clk,
    input  logic                   rst_n,
    mac_if.slave                 mac_slave_if
);
    import top_pkg::*;

    typedef enum logic [1:0] {
        IDLE  = 2'b00,
        CALC  = 2'b01,
        ACCUM = 2'b10,
        DONE  = 2'b11
    } state_t;

    state_t state_reg;

    logic                   is_last_reg;        //내부 2회 카운터용
    input_bus_t             a_reg;              //a를 담은 공간 빼면안댐
    ext_bus_t               p_reg;              //얘도 빼면안댐
    logic                   b_prev;             //부스 알고리즘용
    output_bus_t            acc_reg;            //빼면안댐
    logic [COUNT:0] count;

    output_bus_t            adder_in1, adder_in2;
    logic                   adder_cin;
    output_bus_t            adder_out;

    adder_core fa_inst (
        .a    (adder_in1),
        .b    (adder_in2),
        .cin  (adder_cin),
        .sum  (adder_out)
    );

    output_bus_t            a_ext, p_upper_ext, p_full_ext;

    assign a_ext       = { {(EXT_TOP_WIDTH){a_reg[INPUT_WIDTH-1]}}, a_reg };
    assign p_upper_ext = { {(EXT_TOP_WIDTH){p_reg[EXT_WIDTH-1]}}, p_reg[EXT_WIDTH-1 : INPUT_WIDTH] };
    assign p_full_ext  = { {(TOP_WIDTH){p_reg[EXT_WIDTH-1]}}, p_reg };

    logic [1:0] booth_ctrl;
    assign booth_ctrl = {p_reg[0], b_prev};

    assign mac_slave_if.busy = mac_slave_if.valid_in && (state_reg == CALC);
    assign mac_slave_if.valid_out = is_last_reg && (state_reg == DONE);

    always_comb begin
        if (state_reg == CALC) begin
            adder_in1 = p_upper_ext;
            case (booth_ctrl)
                2'b01: begin
                    adder_in2 = a_ext;
                    adder_cin = 1'b0;
                end
                2'b10: begin
                    adder_in2 = ~a_ext;
                    adder_cin = 1'b1;
                end
                default: begin
                    adder_in2 = '0;
                    adder_cin = 1'b0;
                end
            endcase
        end
        else if (state_reg == ACCUM) begin
            adder_in1 = acc_reg;
            adder_in2 = p_full_ext;
            adder_cin = 1'b0;
        end
        else begin
            adder_in1 = '0;
            adder_in2 = '0;
            adder_cin = 1'b0;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_reg                <= IDLE;
        end else begin
            case (state_reg)
                IDLE: begin
                    if (mac_slave_if.valid_in) begin
                        a_reg                    <= mac_slave_if.a_in;
                        p_reg                    <= {{INPUT_WIDTH{1'b0}}, mac_slave_if.b_in};
                        b_prev                   <= 1'b0;
                        count                    <= '0;

                        acc_reg                  <= '0;
                        state_reg                <= CALC;
                        is_last_reg              <= 1'b0;
                    end
                end

                CALC: begin
                    //mac_slave_if.busy  <= 1'b0;
                    b_prev <= p_reg[0];
                    p_reg  <= {adder_out[INPUT_WIDTH:0], p_reg[INPUT_WIDTH-1:1]};
                    count  <= count + 1'b1;

                    if (count == INPUT_WIDTH - 1) begin
                        state_reg <= ACCUM;
                    end

                end

                ACCUM: begin
                    acc_reg <= adder_out;
                    count   <= '0;
                    if (is_last_reg) begin
                        state_reg <= DONE;
                        //mac_slave_if.valid_out <= 1'b1;

                    end else begin
                        if (mac_slave_if.valid_in) begin
                            a_reg                    <= mac_slave_if.a_in;
                            p_reg                    <= {{INPUT_WIDTH{1'b0}}, mac_slave_if.b_in};
                            b_prev                   <= 1'b0;
                            is_last_reg              <= 1'b1;
                            //mac_slave_if.busy        <= 1'b1;
                            state_reg                <= CALC;
                        end
                    end
                end

                DONE: begin
                    is_last_reg         <=  1'b0;
                    //mac_slave_if.valid_out <= 1'b0;
                    //mac_slave_if.busy      <= 1'b0;
                    state_reg     <= IDLE;
                end

                default: state_reg <= IDLE;
            endcase
        end
    end

    logic is_ovf_pattern;

    assign is_ovf_pattern = acc_reg[7] && ~(acc_reg[6] || acc_reg[5] || acc_reg[4]);
    assign mac_slave_if.c_out[7]   = acc_reg[7] && ~is_ovf_pattern;
    assign mac_slave_if.c_out[6:0] = acc_reg[6:0] | {7{is_ovf_pattern}};

endmodule
