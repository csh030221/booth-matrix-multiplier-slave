module regfile (
    input  logic                   clk,
    input  logic                   rst_n,
    top_if.slave                   top_slave,
    mac_if.master                  mac_master 
);
    import top_pkg::*;

    input_reg_t     top_a_reg;      //a의 4비트 4세트 레지스터
    input_reg_t     top_b_reg;      //b의 4비트 4세트 레지스터
    addr_t          addr_reg;

    output_bus_t         c11_reg;

    typedef enum logic {
        IDLE = 1'b0,
        RUN = 1'b1
        //DONE
    } state_t;

    typedef enum logic [1:0] {
        C11,
        C12,
        C21,
        C22
    } state_counter;

    state_t     state;
    state_counter    idx;
    logic k;

    assign mac_master.a_in = top_a_reg[INPUT_WIDTH * {idx[1], k} +: INPUT_WIDTH];
    assign mac_master.b_in = top_b_reg[INPUT_WIDTH * {k, idx[0]} +: INPUT_WIDTH];

    assign top_slave.busy = (state != IDLE);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state               <= IDLE;
            top_slave.valid_out <= 1'b0;
            mac_master.valid_in <= 1'b0;
            k                   <= 1'b0;
            idx                 <= C11;
        end 
        else begin
            case (state)
                IDLE: begin
                    top_slave.valid_out <= 1'b0;
                    mac_master.valid_in <= 1'b0;
                    k                   <= 1'b0;
                    idx                 <= C11;
                    if (top_slave.valid_in) begin
                        state <= RUN;
                    end
                end

                RUN: begin
                    if (mac_master.valid_out) begin
                        k                   <= 1'b0;
                        mac_master.valid_in <= 1'b0;
                        if (idx == C22) begin
                            //state <= DONE;
                            top_slave.valid_out <= 1'b1;
                            mac_master.valid_in <= 1'b0;
                            state               <= IDLE;
                        end else begin
                            idx   <= state_counter'(idx + 1'b1);
                        end
                    end 
                    else if (!mac_master.busy) begin
                        mac_master.valid_in <= 1'b1;
                    end 
                    else begin
                        k                   <= 1'b1;
                        mac_master.valid_in <= 1'b0;
                    end
                end
/*
                DONE: begin
                    top_slave.valid_out <= 1'b1;
                    mac_master.valid_in <= 1'b0;
                    state               <= IDLE;
                end
*/
                default: state <= IDLE;
            endcase
        end
    end

    always_ff @(posedge clk) begin
        if (state == IDLE && top_slave.valid_in) begin
            top_a_reg <= top_slave.input_a;
            top_b_reg <= top_slave.input_b;
            addr_reg  <= top_slave.input_addr;
        end

      
        else if (state == RUN && mac_master.valid_out) begin
            case (idx)
                C11: c11_reg                          <= mac_master.c_out; // C11 저장
                C12: top_a_reg[7:0]                   <= mac_master.c_out; // 다 쓴 A의 1행에 C12 덮어쓰기
                C21: {top_b_reg[11:8], top_b_reg[3:0]} <= mac_master.c_out; // 다 쓴 B의 1열에 C21 덮어쓰기
                C22: top_a_reg[15:8]                  <= mac_master.c_out; // 다 쓴 A의 2행에 C22 덮어쓰기
            endcase
        end
    end
    assign top_slave.output_addr = addr_reg;
    assign top_slave.output_c = {
        top_a_reg[15:8],                   // C22 (8-bit)
        top_b_reg[11:8], top_b_reg[3:0],   // C21 (8-bit)
        top_a_reg[7:0],                    // C12 (8-bit)
        c11_reg                            // C11 (8-bit)
    };
endmodule