# Run in Vivado 2022.2 from any directory. Supply a fresh output directory.
set root [file dirname [file dirname [file normalize [info script]]]]
if {[llength $argv] != 1} {error "Usage: build.tcl -tclargs NEW_DIRECTORY"}
set out [file normalize [lindex $argv 0]]
if {[file exists $out]} {error "Choose a new directory. Refusing to overwrite $out"}
set proj [file join $out project]
set rpt [file join $out reports]
file mkdir $rpt
create_project tdc_core $proj -part xc7z020clg484-1
set_property target_language Verilog [current_project]
set_property target_simulator XSim [current_project]
set_property AUTO_INCREMENTAL_CHECKPOINT 0 [get_runs synth_1]
set_property -name {STEPS.SYNTH_DESIGN.ARGS.MORE OPTIONS} -value {-mode out_of_context} -objects [get_runs synth_1]
foreach f {delay_line.sv decoder.sv interval_meter.sv tdc.sv} {
    add_files -norecurse [file join $root rtl $f]
}
add_files -fileset constrs_1 -norecurse [file join $root constraints tdc_ooc.xdc]
set_property top tdc [get_filesets sources_1]
set benches [file join $root sim tb_tdc.sv]
if {[file exists $benches]} {
    add_files -fileset sim_1 -norecurse $benches
    set_property top tb_tdc [get_filesets sim_1]
    set_property xsim.simulate.runtime all [get_filesets sim_1]
}
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
set_param general.maxThreads 4
proc finish_run {r} {
    wait_on_run $r
    set s [get_property STATUS [get_runs $r]]
    puts "RUN_STATUS $r $s"
    if {![string match "*Complete*" $s] || [string match "*ERROR*" $s]} {error "$r failed"}
}
launch_runs synth_1 -jobs 2
finish_run synth_1
open_run synth_1
if {[llength [get_cells -quiet -hier -filter {REF_NAME =~ IBUF* || REF_NAME =~ OBUF* || REF_NAME =~ MMCME*}]]} {
    error "unexpected board buffers or clock generators"
}
report_utilization -file [file join $rpt synth_utilization.rpt]
report_timing_summary -file [file join $rpt synth_timing.rpt]
close_design
launch_runs impl_1 -to_step route_design -jobs 2
finish_run impl_1
open_run impl_1
source [file join $root scripts reports.tcl]
close_project
puts "PASS_TDC_BUILD"
