`timescale 1ns / 1ps

module cordic_lab3_top #(
  parameter int          MEM_DEPTH  = 24,
  parameter logic [31:0] IP_VERSION = 32'h0001_0000
)(
  input  logic        i_clk,
  input  logic        i_rst,

  input  logic        i_avalon_read,
  input  logic        i_avalon_write,
  input  logic [15:0] i_avalon_address,
  input  logic [31:0] i_avalon_writedata,
  input  logic [3:0]  i_avalon_byteenable,

  output logic        o_avalon_waitrequest,
  output logic        o_avalon_readdatavalid,
  output logic        o_avalon_writeresponsevalid,
  output logic [31:0] o_avalon_readdata,
  output logic [1:0]  o_avalon_response
);

  logic        start;
  logic        soft_rst;
  logic        start_cmd, rst_cmd;
  logic        write_cmd, read_cmd;
  logic        invalid_command;
  logic [4:0]  iterations;
  logic        write_word;
  logic [16:0] input_word;
  logic        read_word;
  logic [15:0] output_word;
  logic [2:0]  status;
  logic        invalid_state;
  logic        bad_iterations;
  logic        input_full;

  localparam int ADDR_WIDTH = (MEM_DEPTH > 1) ? $clog2(MEM_DEPTH) : 1;
  logic [16:0] ram_word;
  logic [ADDR_WIDTH-1:0] wr_addr, rd_addr;
  logic [4:0] active_iterations;
  logic store_word, fetch_word, push_result, pop_result;
  logic pipe_valid_in, pipe_valid_out, fifo_full, fifo_empty;
  logic [15:0] pipe_result, fifo_word, result_data;
  logic result_valid;
  logic write_pending;
  logic bus_blocked;
  logic [1:0] write_response;

  avalon_mm_intf #(.DATA_WIDTH(32), .ADDR_WIDTH(16)) avalon_if();

  // PeakRDL acknowledges combinationally. Delay the next request while
  // the core consumes the command, and register the Avalon-MM response.
  assign bus_blocked          = i_rst || write_pending;
  assign o_avalon_waitrequest = bus_blocked || avalon_if.waitrequest;
  assign avalon_if.read       = i_avalon_read && !i_avalon_write && !bus_blocked;
  assign avalon_if.write      = i_avalon_write && !bus_blocked;
  assign avalon_if.address    = i_avalon_address;
  assign avalon_if.writedata  = i_avalon_writedata;
  assign avalon_if.byteenable = i_avalon_byteenable;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      write_response <= '0;
    else if( avalon_if.writeresponsevalid )
      write_response <= avalon_if.response;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      o_avalon_readdata <= '0;
    else if( avalon_if.readdatavalid )
      o_avalon_readdata <= avalon_if.readdata;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      o_avalon_response <= '0;
    else if( avalon_if.readdatavalid )
      o_avalon_response <= avalon_if.response;
    else if( write_pending )
      o_avalon_response <= write_response;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      write_pending <= 1'b0;
    else
      write_pending <= avalon_if.writeresponsevalid;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      o_avalon_writeresponsevalid <= 1'b0;
    else
      o_avalon_writeresponsevalid <= write_pending;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      o_avalon_readdatavalid <= 1'b0;
    else
      o_avalon_readdatavalid <= avalon_if.readdatavalid;

  assign start           = start_cmd && !rst_cmd;
  assign soft_rst        = rst_cmd && !start_cmd;
  assign write_word      = write_cmd && !read_cmd;
  assign read_word       = read_cmd && !write_cmd;
  assign invalid_command = (start_cmd && rst_cmd) || (write_cmd && read_cmd);

  wrapper #(
    .IP_VERSION ( IP_VERSION )
  ) avalon_inst (
    .i_clk                  ( i_clk                 ),
    .i_rst                  ( i_rst                 ),
    .avalon_if              ( avalon_if             ),

    .o_start                ( start_cmd             ),
    .o_rst_cmd              ( rst_cmd               ),
    .o_iterations           ( iterations            ),
    .o_write_word           ( write_cmd             ),
    .o_input_word           ( input_word            ),
    .o_read_word            ( read_cmd              ),

    .i_srst             ( soft_rst              ),
    .i_status               ( status                ),
    .i_output_word          ( output_word           ),
    .i_invalid_command      ( invalid_command       ),
    .i_invalid_state        ( invalid_state         ),
    .i_bad_iterations       ( bad_iterations        ),
    .i_input_full           ( input_full            )
  );

  cordic_control #(
    .MEM_DEPTH  ( MEM_DEPTH  ),
    .ADDR_WIDTH ( ADDR_WIDTH )
  ) control_inst (
    .i_clk            ( i_clk             ),
    .i_rst            ( i_rst             ),
    .i_srst           ( soft_rst          ),

    .i_start          ( start             ),
    .i_write_word     ( write_word        ),
    .i_read_word      ( read_word         ),
    .i_iterations     ( iterations        ),
    .i_pipe_valid_out ( pipe_valid_out    ),
    .i_fifo_full      ( fifo_full         ),
    .i_fifo_empty     ( fifo_empty        ),

    .o_store_word     ( store_word        ),
    .o_fetch_word     ( fetch_word        ),
    .o_push_result    ( push_result       ),
    .o_pop_result     ( pop_result        ),
    .o_wr_addr        ( wr_addr           ),
    .o_rd_addr        ( rd_addr           ),
    .o_iterations     ( active_iterations ),
    .o_status         ( status            ),
    .o_invalid_state  ( invalid_state     ),
    .o_bad_iterations ( bad_iterations    ),
    .o_input_full     ( input_full        )
  );

  cordic_ram #(.DATA_WIDTH(17), .MEM_DEPTH(MEM_DEPTH), .ADDR_WIDTH(ADDR_WIDTH)) ram_inst (
    .i_clk     ( i_clk                              ),
    .i_rst     ( i_rst                              ),
    .i_wr_en   ( store_word && !i_rst && !soft_rst   ),
    .i_wr_addr ( wr_addr                            ),
    .i_wr_data ( input_word                         ),
    .i_rd_en   ( fetch_word                         ),
    .i_rd_addr ( rd_addr                            ),
    .o_rd_data ( ram_word                           )
  );

  // The validity bits hide uninitialized data after either reset.
  always_ff @( posedge i_clk )
    if( pop_result )
      result_data <= fifo_word;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      pipe_valid_in <= 1'b0;
    else if( soft_rst )
      pipe_valid_in <= 1'b0;
    else
      pipe_valid_in <= fetch_word;

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      result_valid <= 1'b0;
    else if( soft_rst )
      result_valid <= 1'b0;
    else if( pop_result )
      result_valid <= 1'b1;

  assign output_word = result_valid ? result_data : 16'b0;

  cordic_pipeline cordic_inst (
    .i_clk      ( i_clk             ),
    .i_rst      ( i_rst             ),
    .i_srst     ( soft_rst          ),

    .i_valid    ( pipe_valid_in     ),
    .i_sel      ( ram_word[16]      ),
    .i_angle    ( ram_word[15:0]    ),
    .i_iter_sel ( active_iterations ),

    .o_valid    ( pipe_valid_out    ),
    .o_result   ( pipe_result       )
  );

  cordic_fifo #(
    .DATA_WIDTH ( 16         ),
    .ADDR_WIDTH ( ADDR_WIDTH )
  ) fifo_inst (
    .i_clk   ( i_clk       ),
    .i_rst   ( i_rst       ),
    .i_srst  ( soft_rst    ),

    .i_wr_en ( push_result ),
    .i_data  ( pipe_result ),
    .o_full  ( fifo_full   ),

    .i_rd_en ( pop_result  ),
    .o_data  ( fifo_word   ),
    .o_empty ( fifo_empty  )
  );

endmodule
