# Synthesize and implement the processing engine for an Artix-7 and write
# utilization and timing reports to build/vivado/.
#
#   vivado -mode batch -source scripts/vivado_synth.tcl
# or, in the Vivado Tcl console (with the project closed):
#   cd <repo root>; source scripts/vivado_synth.tcl
#
# Out-of-context run: no pin constraints needed. Clock target 100 MHz.

set part xc7a35tcpg236-1
set out  build/vivado
file mkdir $out

read_verilog -sv [list rtl/Instruct.sv rtl/MainMem.sv rtl/Execution.sv \
                       rtl/IntegerAlu.sv rtl/MatrixAlu.sv rtl/pe_synth_top.sv]
set_property include_dirs rtl [current_fileset]

synth_design -top pe_synth_top -part $part -mode out_of_context -include_dirs rtl
create_clock -name clk -period 10.000 [get_ports Clk]
report_utilization -file $out/utilization_synth.rpt

opt_design
place_design
route_design
report_utilization    -file $out/utilization.rpt
report_timing_summary -file $out/timing_summary.rpt -max_paths 5
# Worst path into each distinct endpoint, so paths other than the single slowest show up
report_timing -max_paths 40 -nworst 1 -unique_pins -sort_by group -file $out/timing_paths.rpt
report_utilization -hierarchical -file $out/utilization_by_module.rpt

puts "\nReports written to $out/"
set fh [open $out/utilization.rpt r]
foreach line [split [read $fh] "\n"] {
  if {[regexp {Slice LUTs|Slice Registers|DSPs|Block RAM Tile} $line]} { puts $line }
}
close $fh
set fh [open $out/timing_summary.rpt r]
set lines [split [read $fh] "\n"]
close $fh
set i [lsearch -regexp $lines {^\s+WNS\(ns\)}]
if {$i >= 0} { puts [join [lrange $lines $i [expr {$i + 2}]] "\n"] }
# Max clock: for each of the worst paths, scale its delay by period/requirement
# (half-cycle rising-to-falling paths only get half the period), and report
# the path that needs the longest clock period.
set need_max 0.0
set worst_path ""
foreach p [get_timing_paths -max_paths 200 -nworst 1 -setup] {
  set req [get_property REQUIREMENT $p]
  if {$req <= 0} { continue }
  set need [expr {($req - [get_property SLACK $p]) * 10.0 / $req}]
  if {$need > $need_max} { set need_max $need; set worst_path $p }
}
puts [format "Estimated max clock %.1f MHz (needs a %.2f ns period), limited by:" [expr {1000.0 / $need_max}] $need_max]
puts "  [get_property STARTPOINT_PIN $worst_path] -> [get_property ENDPOINT_PIN $worst_path]"
