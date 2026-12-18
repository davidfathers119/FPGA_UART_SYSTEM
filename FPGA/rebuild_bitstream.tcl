set project_dir [file normalize [file dirname [info script]]]
open_project [file join $project_dir Final_project_PL.xpr]

set route_directive [get_property STEPS.ROUTE_DESIGN.ARGS.DIRECTIVE [get_runs impl_1]]
if {$route_directive ne "Explore"} {
    error "Expected Explore route directive, got $route_directive"
}

reset_run impl_1
reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

set run_status [get_property STATUS [get_runs impl_1]]
puts "Implementation status: $run_status"
if {[string first "Complete" $run_status] < 0} {
    error "Implementation did not complete successfully"
}

close_project
