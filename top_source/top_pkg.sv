package top_pkg;
    localparam int INPUT_WIDTH  = 4;
    localparam int ADDR_WIDTH = 4;
    localparam int OUTPUT_WIDTH = 8;

    localparam int INPUT_REGFILE_WIDTH = 4 * INPUT_WIDTH;
    localparam int OUTPUT_REGFILE_WIDTH = 4 * OUTPUT_WIDTH;
    localparam int COUNT = $clog2(INPUT_WIDTH);
    localparam int EXT_WIDTH   = 2 * INPUT_WIDTH;       // extended width for partial product.
    localparam int EXT_TOP_WIDTH   = OUTPUT_WIDTH - INPUT_WIDTH;  // width of the adder for accumulation.
    localparam int TOP_WIDTH   = OUTPUT_WIDTH - EXT_WIDTH;  // width of the adder for accumulation.

    typedef logic signed [INPUT_WIDTH-1:0]  input_bus_t;
    typedef logic signed [OUTPUT_WIDTH-1:0] output_bus_t;
    typedef logic signed [EXT_WIDTH-1:0]    ext_bus_t;
    typedef logic signed [EXT_TOP_WIDTH-1:0] ext_top_bus_t;
    typedef logic signed [TOP_WIDTH-1:0]     top_bus_t;
    typedef logic [ADDR_WIDTH-1:0]     addr_t;
    typedef logic [INPUT_REGFILE_WIDTH-1:0]     input_reg_t;
    typedef logic [OUTPUT_REGFILE_WIDTH-1:0]     output_reg_t;

endpackage