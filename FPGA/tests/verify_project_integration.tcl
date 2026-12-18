set test_dir [file normalize [file dirname [info script]]]
set project_dir [file dirname $test_dir]
set source_project [file join $project_dir Final_project_PL.xpr]
set work_dir [file join $::env(TEMP) "uart_demo_synth_[pid]"]

file mkdir $work_dir
cd $work_dir
open_project $source_project
update_compile_order -fileset sources_1
synth_design -top uart_demo -part xc7a35tcsg324-1
opt_design
place_design
phys_opt_design
route_design -directive Explore
report_utilization
report_timing_summary -delay_type min_max -report_unconstrained
report_drc
report_timing -delay_type max -max_paths 5 -nworst 1 -input_pins
report_timing_summary -delay_type min_max -report_unconstrained
close_project
file delete -force $work_dir
