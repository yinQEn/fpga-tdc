set signals {
    /tb_tdc/reset /tb_tdc/start_signal /tb_tdc/stop_signal
    /tb_tdc/result_valid /tb_tdc/timeout /tb_tdc/coarse_count
    /tb_tdc/start_code /tb_tdc/stop_code /tb_tdc/nominal_ps
    /tb_tdc/dut/a_valid /tb_tdc/dut/b_valid
}
open_vcd batch.vcd
foreach sig $signals {
    set obj [get_objects $sig]
    if {![llength $obj]} {error "Missing signal $sig"}
    log_wave $obj
    log_vcd $obj
}
log_wave [get_objects /tb_tdc/clk]
run all
close_vcd
quit
