set test_dir [file normalize [file dirname [info script]]]
set project_dir [file dirname $test_dir]
set work_dir [file join $::env(TEMP) "adc_spectrum_sim_[pid]"]

create_project -force adc_spectrum_sim $work_dir -part xc7a35tcsg324-1
set_property target_language Verilog [current_project]
add_files [file join $project_dir adc_spectrum.v]
add_files -fileset sim_1 [file join $test_dir adc_spectrum_tb.v]
set_property top adc_spectrum_tb [get_filesets sim_1]
update_compile_order -fileset sim_1
launch_simulation -simset sim_1 -mode behavioral
run all
close_sim
close_project
file delete -force $work_dir
