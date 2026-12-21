onerr {resume}
add list -bin /test_bench/clk
add list -hex /test_bench/DUT/the_cpu_0/i_readdata
add list -hex /test_bench/DUT/the_cpu_0/i_readdatavalid
add list -hex /test_bench/DUT/the_cpu_0/i_waitrequest
add list -hex /test_bench/DUT/the_cpu_0/i_address
add list -hex /test_bench/DUT/the_cpu_0/i_read
add list -hex /test_bench/DUT/the_cpu_0/clk
add list -hex /test_bench/DUT/the_cpu_0/reset_n
add list -hex /test_bench/DUT/the_cpu_0/d_readdata
add list -hex /test_bench/DUT/the_cpu_0/d_waitrequest
add list -hex /test_bench/DUT/the_cpu_0/d_address
add list -hex /test_bench/DUT/the_cpu_0/d_byteenable
add list -hex /test_bench/DUT/the_cpu_0/d_read
add list -hex /test_bench/DUT/the_cpu_0/d_write
add list -hex /test_bench/DUT/the_cpu_0/d_writedata
add list -hex /test_bench/DUT/the_cpu_0/d_irq
add list -hex /test_bench/DUT/the_cpu_0/the_cpu_0_test_bench/W_pcb
add list -asc /test_bench/DUT/the_cpu_0/the_cpu_0_test_bench/W_vinst
add list -hex /test_bench/DUT/the_cpu_0/the_cpu_0_test_bench/W_valid
add list -hex /test_bench/DUT/the_cpu_0/the_cpu_0_test_bench/W_iw
add list -bin /test_bench/DUT/the_onchip_memory2_0/chipselect
add list -bin /test_bench/DUT/the_onchip_memory2_0/write
add list -hex /test_bench/DUT/the_onchip_memory2_0/address
add list -bin /test_bench/DUT/the_onchip_memory2_0/byteenable
add list -hex /test_bench/DUT/the_onchip_memory2_0/readdata
add list -hex /test_bench/DUT/the_onchip_memory2_0/writedata
configure list -usestrobe 0
configure list -strobestart {0 ps} -strobeperiod {0 ps}
configure list -delta none
configure list -usegating 1
configure list -gateexpr { /test_bench/clk'rising }