create_clock -name clk -period 16.0 [get_ports clk]

set data_inputs [remove_from_collection [all_inputs] [get_ports clk]]
set_clock_uncertainty -setup 1.5 [get_clocks clk]
set_clock_uncertainty -hold 0.4 [get_clocks clk]
set_clock_latency -source 1.5 [get_clocks clk]


set_input_delay -clock clk 2.5 $data_inputs
set_output_delay -clock clk 2.5 [all_outputs]
