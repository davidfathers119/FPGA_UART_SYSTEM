set test_dir [file normalize [file dirname [info script]]]
set project_dir [file dirname $test_dir]
set work_dir [file join $::env(TEMP) "adc_integration_sim_[pid]"]
set sim_dir [file join $work_dir adc_integration_sim.sim sim_1 behav xsim]

create_project -force adc_integration_sim $work_dir -part xc7a35tcsg324-1
set_property target_language Verilog [current_project]
add_files [glob -nocomplain [file join $project_dir *.v]]
add_files -fileset sim_1 [file join $test_dir adc_integration_tb.v]
set_property top adc_integration_tb [get_filesets sim_1]
update_compile_order -fileset sim_1
file mkdir $sim_dir
file copy -force [file join $test_dir adc_xadc_stimulus.txt] [file join $sim_dir design.txt]
launch_simulation -simset sim_1 -mode behavioral
run all
close_sim
close_project
file delete -force $work_dir
