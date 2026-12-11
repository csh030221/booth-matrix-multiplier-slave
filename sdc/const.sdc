create_clock -name clk -period 20.0 [get_ports clk]

set data_inputs [remove_from_collection [all_inputs] [get_ports clk]]
set_clock_uncertainty -setup 2.5 [get_clocks clk]
set_clock_uncertainty -hold 0.5 [get_clocks clk]
set_clock_latency -source 2.5 [get_clocks clk]

set_max_area 0
set_input_delay -clock clk 5.0 $data_inputs
set_output_delay -clock clk 5.0 [all_outputs]
#제약 좀 빡세게 넣은거
#set_max_fanout 10  $data_inputs
#set_max_transition 2.5 $data_inputs
#set_operating_conditions -max "slow_125c"
