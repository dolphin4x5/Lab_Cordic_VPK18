`timescale 1ns / 1ps

module cordic_avalon (
  input  logic        i_clk,
  input  logic        i_rst,

  input  logic [5:0]  i_address,
  input  logic        i_read,
  input  logic        i_write,
  input  logic [31:0] i_writedata,
  input  logic [3:0]  i_byteenable,
  output logic        o_waitrequest,

  output logic [31:0] o_readdata,
  output logic        o_readdatavalid,
  output logic        o_writeresponsevalid,
  output logic [1:0]  o_response,

  output logic        o_reg_req,
  output logic        o_reg_write,
  output logic [7:0]  o_reg_addr,
  output logic [31:0] o_reg_wdata,
  output logic [31:0] o_reg_wbiten,
  input  logic        i_reg_wr_err,
  input  logic        i_reg_rd_err,
  input  logic [31:0] i_reg_rdata
);

  localparam logic [1:0] OKAY   = 2'b00;
  localparam logic [1:0] SLVERR = 2'b10;

  logic read_accepted;
  logic write_accepted;
  logic write_pending;
  logic write_error;

  // Give single-pulse commands one cycle to update the CORDIC before
  // accepting the next request.
  assign o_waitrequest = i_rst || write_pending;
  assign write_accepted = i_write && ( !o_waitrequest );
  assign read_accepted  = i_read && ( !i_write ) && ( !o_waitrequest );

  assign o_reg_req    = read_accepted || write_accepted;
  assign o_reg_write  = write_accepted;
  assign o_reg_addr   = { i_address, 2'b00 };
  assign o_reg_wdata  = i_writedata;
  assign o_reg_wbiten = { {8{i_byteenable[3]}}, {8{i_byteenable[2]}},
                          {8{i_byteenable[1]}}, {8{i_byteenable[0]}} };

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst ) begin
      write_pending        <= 1'b0;
      write_error          <= 1'b0;
      o_readdata           <= '0;
      o_readdatavalid      <= 1'b0;
      o_writeresponsevalid <= 1'b0;
      o_response           <= OKAY;
    end else begin
      write_pending        <= write_accepted;
      o_readdatavalid      <= read_accepted;
      o_writeresponsevalid <= write_pending;

      if( write_accepted )
        write_error <= i_reg_wr_err;

      if( read_accepted ) begin
        o_readdata <= i_reg_rdata;
        o_response <= ( i_reg_rd_err ) ? ( SLVERR ) : ( OKAY );
      end else if( write_pending ) begin
        o_response <= ( write_error ) ? ( SLVERR ) : ( OKAY );
      end
    end
  end

endmodule
