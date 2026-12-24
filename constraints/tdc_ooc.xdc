# Standalone timing model for the xc7z020clg484-1 experiment only.
# Do not import these boundary budgets unchanged into a larger design.
create_clock -name sample_clk -period 5.000 [get_ports clk]
set_property HD.CLK_SRC BUFGCTRL_X0Y16 [get_ports clk]
# Model upstream and downstream registers on the same global clock tree.
# The timeout FF clock pin is the local reference, not an external pin.
set_input_delay -clock sample_clk -reference_pin [get_pins measure/timeout_reg/C] -max 1.000 [get_ports reset]
set_input_delay -clock sample_clk -reference_pin [get_pins measure/timeout_reg/C] -min 0.150 [get_ports reset]
set_output_delay -clock sample_clk -reference_pin [get_pins measure/timeout_reg/C] -max 1.000 [all_outputs]
set_output_delay -clock sample_clk -reference_pin [get_pins measure/timeout_reg/C] -min 0.000 [all_outputs]

# The carry chain creates a physical delay. Only its first sampling
# bank is asynchronous. Bank 1 to bank 2 must still meet timing.
set_false_path -from [get_ports start_signal] -to [get_cells -hier -filter {NAME =~ *delay_line_start*capture_ff}]
set_false_path -from [get_ports stop_signal]  -to [get_cells -hier -filter {NAME =~ *delay_line_stop*capture_ff}]
set_property LOC SLICE_X26Y0 [get_cells -hier -filter {NAME =~ *delay_line_start*first_carry}]
set_property LOC SLICE_X27Y0 [get_cells -hier -filter {NAME =~ *delay_line_stop*first_carry}]
