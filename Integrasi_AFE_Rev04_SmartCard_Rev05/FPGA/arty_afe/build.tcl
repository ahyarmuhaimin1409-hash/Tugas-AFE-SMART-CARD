set here [file dirname [file normalize [info script]]]
cd [file dirname $here]
set top arty_afe_top
set adds {}
if {$argc == 1 && [lindex $argv 0] eq "8051"} {set top arty_afe_8051_top}
set out [file join $here build_$top]
file mkdir $out
set f [open [file join $here sources.f]]
foreach src [split [string trim [read $f]] "\n"] {read_verilog -sv $src}
close $f
if {$top eq "arty_afe_8051_top"} {
    set inc [file normalize 02_rtl/oc8051/rtl/verilog]
    set adds [list -include_dirs [list $inc]]
    foreach v [glob $inc/*.v] {
        if {[file tail $v] ni {oc8051_alu_test.v oc8051_defines.v oc8051_timescale.v}} {read_verilog $v}
    }
    read_verilog -sv 02_rtl/r4_fdt_soc/oc8051_fw_rom.sv
    read_verilog -sv 02_rtl/r4_fdt_soc/soc_picc_8051_top.sv
    foreach m [glob 05_fpga/mem/fw_picc_lane*.mem] {file copy -force $m $out}
}
read_verilog -sv [file join $here $top.sv]
read_xdc [file join $here arty_afe.xdc]
cd $out
synth_design {*}$adds -top $top -part xc7a100tcsg324-1
opt_design
place_design
route_design
report_timing_summary -file $out/timing.rpt
report_drc -file $out/drc.rpt
report_cdc -file $out/cdc.rpt
foreach mode {max min} {
    set p [get_timing_paths -delay_type $mode -max_paths 1]
    if {[llength $p] == 0 || [get_property SLACK $p] < 0} {error "Timing $mode gagal, periksa timing.rpt"}
}
write_bitstream -force $out/${top}.bit
