  //Example instantiation for system 'Lab_Cordic'
  Lab_Cordic Lab_Cordic_inst
    (
      .clk_0                                                  (clk_0),
      .in_port_to_the_sw                                      (in_port_to_the_sw),
      .o_avalon_response_from_the_cordic_lab3_top_0           (o_avalon_response_from_the_cordic_lab3_top_0),
      .o_avalon_writeresponsevalid_from_the_cordic_lab3_top_0 (o_avalon_writeresponsevalid_from_the_cordic_lab3_top_0),
      .out_port_from_the_Led                                  (out_port_from_the_Led),
      .reset_n                                                (reset_n),
      .timeout_pulse_from_the_timer_0                         (timeout_pulse_from_the_timer_0)
    );

