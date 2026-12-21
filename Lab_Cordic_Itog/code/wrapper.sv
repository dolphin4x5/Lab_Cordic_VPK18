`timescale 1ns / 1ps

module wrapper #(
  parameter logic [31:0] IP_VERSION = 32'h0001_0000
)(
  input  logic        i_clk,
  input  logic        i_rst,

  avalon_mm_intf.agent avalon_if,

  output logic        o_start,
  output logic        o_rst_cmd,
  output logic [4:0]  o_iterations,
  output logic        o_write_word,
  output logic [16:0] o_input_word,
  output logic        o_read_word,

  input  logic        i_srst,
  input  logic [2:0]  i_status,
  input  logic [15:0] i_output_word,
  input  logic        i_invalid_command,
  input  logic        i_invalid_state,
  input  logic        i_bad_iterations,
  input  logic        i_input_full
);

  import reg_pkg::*;

  cordic_regs__in_t  hwif_in;
  cordic_regs__out_t hwif_out;

  assign o_start      = hwif_out.csr.control.start.value;
  assign o_rst_cmd    = hwif_out.csr.control.rst_core.value;
  assign o_iterations = hwif_out.csr.num_iterations.value.value;
  assign o_write_word = hwif_out.csr.memory_control.write_word.value;
  assign o_input_word = hwif_out.csr.input_memory_data.value.value;
  assign o_read_word  = hwif_out.csr.memory_control.read_word.value;

  assign hwif_in.csr.version.value.next                = IP_VERSION;
  assign hwif_in.csr.status.value.next                 = i_status;
  assign hwif_in.csr.output_memory_data.value.next     = i_output_word;
  assign hwif_in.csr.error_flags.invalid_command.hwset = i_invalid_command;
  assign hwif_in.csr.error_flags.invalid_state.hwset   = i_invalid_state;
  assign hwif_in.csr.error_flags.bad_iterations.hwset  = i_bad_iterations;
  assign hwif_in.csr.error_flags.input_full.hwset      = i_input_full;

  cordic_regs regs_inst (
    .i_clk      ( i_clk      ),
    .i_rst      ( i_rst      ),
    .i_srst ( i_srst ),
    .avalon_if  ( avalon_if  ),
    .i_hwif     ( hwif_in    ),
    .o_hwif     ( hwif_out   )
  );
endmodule
