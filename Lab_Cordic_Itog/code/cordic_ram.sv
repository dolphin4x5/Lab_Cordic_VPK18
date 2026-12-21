`timescale 1ns / 1ps

module cordic_ram #(
  parameter int DATA_WIDTH = 17,
  parameter int MEM_DEPTH = 24,
  parameter int ADDR_WIDTH = (MEM_DEPTH > 1) ? $clog2(MEM_DEPTH) : 1
)(
  input  logic                  i_clk,
  input  logic                  i_rst,

  input  logic                  i_wr_en,
  input  logic [ADDR_WIDTH-1:0] i_wr_addr,
  input  logic [DATA_WIDTH-1:0] i_wr_data,
  input  logic                  i_rd_en,
  input  logic [ADDR_WIDTH-1:0] i_rd_addr,
  output logic [DATA_WIDTH-1:0] o_rd_data
);

  logic [DATA_WIDTH-1:0] mem [0:MEM_DEPTH-1];
  logic [DATA_WIDTH-1:0] rd_data;
  logic                  rd_initialized;

  // Clearing the contents would prevent block RAM inference.
  always_ff @( posedge i_clk )
    if( i_wr_en )
      mem[i_wr_addr] <= i_wr_data;

  always_ff @( posedge i_clk )
    if( i_rd_en )
      rd_data <= mem[i_rd_addr];

  always_ff @( posedge i_clk or posedge i_rst )
    if( i_rst )
      rd_initialized <= 1'b0;
    else if( i_rd_en )
      rd_initialized <= 1'b1;

  assign o_rd_data = ( rd_initialized ) ? ( rd_data ) : ( '0 );

endmodule
