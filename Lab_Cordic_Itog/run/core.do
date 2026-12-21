if {![file isdirectory work]} {
    vlib work
}

vlog -sv ../code/cordic_iteration.sv ../code/cordic_pipeline.sv ../code/cordic_pipeline_tb.sv
vsim work.cordic_pipeline_tb
add wave -r sim:/cordic_pipeline_tb/*
vcd file cordic_core.vcd
vcd add sim:/cordic_pipeline_tb/clk sim:/cordic_pipeline_tb/rst sim:/cordic_pipeline_tb/srst
vcd add sim:/cordic_pipeline_tb/valid_in sim:/cordic_pipeline_tb/select_cos sim:/cordic_pipeline_tb/angle
vcd add sim:/cordic_pipeline_tb/iterations sim:/cordic_pipeline_tb/valid_out
vcd add sim:/cordic_pipeline_tb/result sim:/cordic_pipeline_tb/reference_out
run -all
