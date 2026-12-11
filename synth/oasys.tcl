# Run from build/oasys so tool-generated logs stay alongside the reports.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file join $root build oasys]
set vcd [file join $root build top_matrixmultplier_wave.vcd]
foreach var {TECH_LEF CELL_LEF CELL_LIB} {
    if {![info exists env($var)] || ![file isfile $env($var)]} {
        error "Set $var to the absolute path of your technology input file."
    }
}
if {![file isfile $vcd]} {error "Run tb_top_matrixmultplier to generate $vcd."}
file mkdir $out

read_lef $env(TECH_LEF)
read_library $env(CELL_LIB) -target_library default
read_lef $env(CELL_LEF)
set_target_library default

foreach rtl {
    top_source/top_pkg.sv
    top_source/top_if.sv
    rtl/mac_if.sv
    rtl/regfile.sv
    rtl/kogge_stone.sv
    rtl/slave_core.sv
    rtl/top_matrixmultplier.sv
} {
    read_verilog -sv [file join $root $rtl]
}
current_design top_matrixmultplier
synthesize -module top_matrixmultplier
read_sdc [file join $root sdc const.sdc]
read_vcd -scope tb_top_matrixmultplier/dut $vcd
optimize

report_timing > [file join $out timing.rpt]
report_area   > [file join $out area.rpt]
report_power  > [file join $out power.rpt]
report_design_metrics > [file join $out design_metrics.rpt]
write_verilog [file join $out top_syn.v]
write_db [file join $out mac_syn_result.odb]
exit
