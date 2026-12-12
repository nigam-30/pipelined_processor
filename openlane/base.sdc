# Clock definition (parameterized by CLOCK_PERIOD in OpenLane config)
create_clock -name clk -period $::env(CLOCK_PERIOD) [get_ports clk]
set_clock_uncertainty 0.25 [get_clocks clk]
set_clock_transition 0.15 [get_clocks clk]

# Input / Output timing budgets
set_input_delay -clock clk 2.0 [get_ports {rst imem_we imem_waddr[*] imem_wdata[*]}]
set_output_delay -clock clk 2.0 [get_ports {result[*] zero_flag halt_flag}]
