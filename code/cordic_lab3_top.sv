`timescale 1ns / 1ps

module cordic_lab3_top #(
  parameter int MEM_DEPTH = 24,
  parameter logic [31:0] IP_VERSION = 32'h0001_0000
)(
  input  logic        i_clk,
  input  logic        i_rst_n,

  input  logic [5:0]  i_address,
  input  logic        i_read,
  input  logic        i_write,
  input  logic [31:0] i_writedata,
  input  logic [3:0]  i_byteenable,
  output logic        o_waitrequest,

  output logic [31:0] o_readdata,
  output logic        o_readdatavalid,
  output logic        o_writeresponsevalid,
  output logic [1:0]  o_response
);

  logic        rst;
  logic        reg_srst;
  logic        reg_req;
  logic        reg_write;
  logic [7:0]  reg_addr;
  logic [31:0] reg_wdata;
  logic [31:0] reg_wbiten;
  logic        reg_wr_err;
  logic        reg_rd_err;
  logic [31:0] reg_rdata;

  logic        control_start;
  logic        control_reset;
  logic        memory_read;
  logic        memory_write;
  logic [4:0]  num_iterations;
  logic [16:0] input_word;
  logic [15:0] output_word;
  logic [2:0]  status;

  logic        soft_reset;
  logic        invalid_command;
  logic        invalid_state;
  logic        bad_iterations;
  logic        input_full;

  assign rst             = !i_rst_n;
  assign soft_reset      = control_reset && ( !control_start );
  assign reg_srst        = rst || soft_reset;
  assign invalid_command = ( control_reset && control_start ) ||
                           ( memory_read && memory_write );

  cordic_avalon avalon_inst (
    .i_clk                ( i_clk                ),
    .i_rst                ( rst                  ),

    .i_address            ( i_address            ),
    .i_read               ( i_read               ),
    .i_write              ( i_write              ),
    .i_writedata          ( i_writedata          ),
    .i_byteenable         ( i_byteenable         ),
    .o_waitrequest        ( o_waitrequest        ),

    .o_readdata           ( o_readdata           ),
    .o_readdatavalid      ( o_readdatavalid      ),
    .o_writeresponsevalid ( o_writeresponsevalid ),
    .o_response           ( o_response           ),

    .o_reg_req            ( reg_req              ),
    .o_reg_write          ( reg_write            ),
    .o_reg_addr           ( reg_addr             ),
    .o_reg_wdata          ( reg_wdata            ),
    .o_reg_wbiten         ( reg_wbiten           ),
    .i_reg_wr_err         ( reg_wr_err           ),
    .i_reg_rd_err         ( reg_rd_err           ),
    .i_reg_rdata          ( reg_rdata            )
  );

  // The generated passthrough block responds on the request cycle.
  cordic_regs regs_inst (
    .i_clk                                  ( i_clk           ),
    .i_srst                                 ( reg_srst        ),

    .i_cpuif_req                            ( reg_req         ),
    .i_cpuif_req_is_wr                      ( reg_write       ),
    .i_cpuif_addr                           ( reg_addr        ),
    .i_cpuif_wr_data                        ( reg_wdata       ),
    .i_cpuif_wr_biten                       ( reg_wbiten      ),
    .o_cpuif_req_stall_wr                   (                 ),
    .o_cpuif_req_stall_rd                   (                 ),
    .o_cpuif_rd_ack                         (                 ),
    .o_cpuif_rd_err                         ( reg_rd_err      ),
    .o_cpuif_rd_data                        ( reg_rdata       ),
    .o_cpuif_wr_ack                         (                 ),
    .o_cpuif_wr_err                         ( reg_wr_err      ),

    .i_version__value__next                 ( IP_VERSION      ),
    .i_status__value__next                  ( status          ),
    .i_output_memory_data__value__next      ( output_word     ),
    .i_error_flags__invalid_command__hwset  ( invalid_command ),
    .i_error_flags__invalid_state__hwset    ( invalid_state   ),
    .i_error_flags__bad_iterations__hwset   ( bad_iterations  ),
    .i_error_flags__input_full__hwset       ( input_full      ),

    .o_control__start__value                ( control_start   ),
    .o_control__reset_core__value           ( control_reset   ),
    .o_input_memory_data__value__value      ( input_word      ),
    .o_memory_control__read_word__value     ( memory_read     ),
    .o_memory_control__write_word__value    ( memory_write    ),
    .o_num_iterations__value__value         ( num_iterations  )
  );

  cordic_batch #(
    .MEM_DEPTH ( MEM_DEPTH )
  ) batch_inst (
    .i_clk           ( i_clk             ),
    .i_rst           ( rst               ),
    .i_srst          ( soft_reset        ),

    .i_start         ( control_start && ( !control_reset ) ),
    .i_iterations    ( num_iterations    ),
    .o_status        ( status            ),

    .i_write_word    ( memory_write && ( !memory_read ) ),
    .i_input_word    ( input_word        ),
    .i_read_word     ( memory_read && ( !memory_write ) ),
    .o_output_word   ( output_word       ),

    .o_invalid_state ( invalid_state     ),
    .o_bad_iterations ( bad_iterations    ),
    .o_input_full    ( input_full        )
  );

endmodule
