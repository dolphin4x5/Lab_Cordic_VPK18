if {![file isdirectory work]} {
    vlib work
}

vlog -sv ../code/cordic_pipeline.sv
vlog -sv ../code/cordic_fifo.sv
vlog -sv ../code/cordic_regs.sv
vlog -sv ../code/cordic_avalon.sv
vlog -sv ../code/cordic_batch.sv
vlog -sv ../code/cordic_lab3_top.sv
vlog -sv ../code/cordic_lab3_tb.sv

vsim work.cordic_lab3_tb
add wave -r /*
run -all
