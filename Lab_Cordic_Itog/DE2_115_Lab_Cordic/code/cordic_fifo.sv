`timescale 1ns / 1ps

module cordic_fifo #(
  parameter int DATA_WIDTH = 16,
  parameter int ADDR_WIDTH = 6
)(
  input  logic                  i_clk,
  input  logic                  i_rst,
  input  logic                  i_srst,

  input  logic                  i_wr_en,
  input  logic [DATA_WIDTH-1:0] i_data,
  output logic                  o_full,

  input  logic                  i_rd_en,
  output logic [DATA_WIDTH-1:0] o_data,
  output logic                  o_empty
);

  localparam int DEPTH = 1 << ADDR_WIDTH;

  logic [DATA_WIDTH-1:0] mem [DEPTH];

  logic [ADDR_WIDTH:0]   wr_ptr;
  logic [ADDR_WIDTH:0]   rd_ptr;
  logic                  wr_accept;
  logic                  rd_accept;

  assign wr_accept = i_wr_en && ( !o_full );
  assign rd_accept = i_rd_en && ( !o_empty );

  always_ff @( posedge i_clk ) begin
    if( wr_accept && ( !i_rst ) && ( !i_srst ) )
      mem[wr_ptr[ADDR_WIDTH-1:0]] <= i_data;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      wr_ptr <= '0;
    else if( i_srst )
      wr_ptr <= '0;
    else if( wr_accept )
      wr_ptr <= wr_ptr + 1'b1;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      rd_ptr <= '0;
    else if( i_srst )
      rd_ptr <= '0;
    else if( rd_accept )
      rd_ptr <= rd_ptr + 1'b1;
  end

  // The head word stays visible until a read advances the pointer.
  assign o_data  = mem[rd_ptr[ADDR_WIDTH-1:0]];
  assign o_empty = ( wr_ptr == rd_ptr );
  assign o_full  = ( wr_ptr[ADDR_WIDTH-1:0] == rd_ptr[ADDR_WIDTH-1:0] ) &&
                   ( wr_ptr[ADDR_WIDTH] != rd_ptr[ADDR_WIDTH] );

endmodule
