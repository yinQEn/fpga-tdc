report_timing_summary -delay_type min_max -report_unconstrained -check_timing_verbose -max_paths 6 -file [file join $rpt timing.rpt]
report_utilization -hierarchical -file [file join $rpt hierarchy.rpt]
report_utilization -file [file join $rpt utilization.rpt]
report_route_status -file [file join $rpt route.rpt]
report_drc -file [file join $rpt drc.rpt]
report_methodology -file [file join $rpt methodology.rpt]
report_clocks -file [file join $rpt clocks.rpt]
report_exceptions -file [file join $rpt exceptions.rpt]
report_cdc -details -file [file join $rpt cdc.rpt]
set chk [open [file join $rpt physical_checks.txt] w]
foreach side {start stop} {
    set cells [get_cells -hier -filter "NAME =~ *delay_line_${side}* && REF_NAME == CARRY4"]
    set n [llength $cells]
    set c1 [llength [get_cells -hier -filter "NAME =~ *delay_line_${side}*capture_ff"]]
    set c2 [llength [get_cells -hier -filter "NAME =~ *delay_line_${side}*settle_ff"]]
    puts $chk "$side CARRY4=$n CAPTURE=$c1 SETTLE=$c2"
    if {$n != 96 || $c1 != 384 || $c2 != 384} {error "sensor cell count mismatch"}
    set sites {}
    foreach c $cells {lappend sites [get_property LOC $c]}
    puts $chk [lsort -dictionary $sites]
    set column [expr {$side eq "start" ? 26 : 27}]
    for {set i 0} {$i < 96} {incr i} {
        if {[lsearch -exact $sites SLICE_X${column}Y${i}] < 0} {error "wrong carry column or gap in $side"}
    }
    set cap [get_cells -hier -filter "NAME =~ *delay_line_${side}*capture_ff"]
    set sec [get_cells -hier -filter "NAME =~ *delay_line_${side}*settle_ff"]
    set timed [get_timing_paths -from $cap -to $sec -delay_type max -max_paths 384 -nworst 1]
    puts $chk "$side timed capture-to-settle paths: [llength $timed]"
    if {[llength $timed] != 384} {error "untimed settling paths in $side"}
}
set ws [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set wh [get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]
puts $chk "WNS=$ws WHS=$wh"
close $chk
puts "ROUTE_SUMMARY WNS=$ws WHS=$wh"
if {![string is double -strict $ws] || ![string is double -strict $wh] || $ws < 0 || $wh < 0} {error "negative or missing slack"}
if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error}]]} {error "DRC error"}
set fh [open [file join $rpt route.rpt] r]
set route [read $fh]
close $fh
if {![regexp {# of routable nets[. ]+:[ ]*([0-9]+)} $route -> total] ||
    ![regexp {# of fully routed nets[. ]+:[ ]*([0-9]+)} $route -> routed] ||
    ![regexp {# of nets with routing errors[. ]+:[ ]*([0-9]+)} $route -> errors] ||
    $total != $routed || $errors != 0} {error "route check failed"}
puts "ROUTED_NETS $routed/$total"
