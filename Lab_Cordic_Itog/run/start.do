if {![file isdirectory work]} {
    vlib work
}

vlog -sv ../code/cordic_iteration.sv
vlog -sv ../code/cordic_pipeline.sv
vlog -sv ../code/cordic_fifo.sv
vlog -sv ../code/cordic_ram.sv
vlog -sv ../code/avalon_mm_intf.sv
vlog -sv ../code/reg_pkg.sv
vlog -sv ../code/cordic_regs.sv
vlog -sv ../code/wrapper.sv
vlog -sv ../code/cordic_control.sv
vlog -sv ../code/cordic_lab3_top.sv
vlog -sv ../code/cordic_lab3_tb.sv

vsim -voptargs=+acc work.cordic_lab3_tb
set dut sim:/cordic_lab3_tb/dut

add wave -divider {Clock and reset}
add wave $dut/i_clk $dut/i_rst $dut/soft_rst

add wave -divider {Avalon-MM request}
add wave $dut/i_avalon_read $dut/i_avalon_write $dut/o_avalon_waitrequest
add wave -radix hexadecimal $dut/i_avalon_address $dut/i_avalon_writedata
add wave -radix binary $dut/i_avalon_byteenable

add wave -divider {Avalon-MM response}
add wave $dut/o_avalon_readdatavalid $dut/o_avalon_writeresponsevalid
add wave -radix binary $dut/o_avalon_response
add wave -radix hexadecimal $dut/o_avalon_readdata

add wave -divider {CORDIC control and data}
add wave $dut/start
add wave -radix binary $dut/status
add wave -radix unsigned $dut/active_iterations
add wave $dut/store_word $dut/fetch_word
add wave -radix unsigned $dut/wr_addr $dut/rd_addr
add wave -radix hexadecimal $dut/input_word
add wave $dut/pipe_valid_in
add wave -radix hexadecimal $dut/ram_word
add wave $dut/pipe_valid_out
add wave -radix decimal $dut/pipe_result
add wave $dut/push_result $dut/pop_result $dut/fifo_empty
add wave -radix decimal $dut/output_word

run -all
