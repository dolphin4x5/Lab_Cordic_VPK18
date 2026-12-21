// cordic_lab3_top_0.v

// This file was auto-generated as part of a SOPC Builder generate operation.
// If you edit it your changes will probably be lost.

`timescale 1 ps / 1 ps
module cordic_lab3_top_0 (
		input  wire        i_avalon_read,               //   avalon_slave_0.read
		input  wire        i_avalon_write,              //                 .write
		input  wire [15:0] i_avalon_address,            //                 .address
		input  wire [31:0] i_avalon_writedata,          //                 .writedata
		input  wire [3:0]  i_avalon_byteenable,         //                 .byteenable
		output wire        o_avalon_waitrequest,        //                 .waitrequest
		output wire        o_avalon_readdatavalid,      //                 .readdatavalid
		output wire [31:0] o_avalon_readdata,           //                 .readdata
		input  wire        i_clk,                       //       clock_sink.clk
		input  wire        i_rst,                       // clock_sink_reset.reset
		output wire        o_avalon_writeresponsevalid, //      conduit_end.export
		output wire [1:0]  o_avalon_response            //                 .export
	);

	cordic_lab3_top #(
		.MEM_DEPTH  (24),
		.IP_VERSION (32'h00010000)
	) cordic_lab3_top_0 (
		.i_avalon_read               (i_avalon_read),               //   avalon_slave_0.read
		.i_avalon_write              (i_avalon_write),              //                 .write
		.i_avalon_address            (i_avalon_address),            //                 .address
		.i_avalon_writedata          (i_avalon_writedata),          //                 .writedata
		.i_avalon_byteenable         (i_avalon_byteenable),         //                 .byteenable
		.o_avalon_waitrequest        (o_avalon_waitrequest),        //                 .waitrequest
		.o_avalon_readdatavalid      (o_avalon_readdatavalid),      //                 .readdatavalid
		.o_avalon_readdata           (o_avalon_readdata),           //                 .readdata
		.i_clk                       (i_clk),                       //       clock_sink.clk
		.i_rst                       (i_rst),                       // clock_sink_reset.reset
		.o_avalon_writeresponsevalid (o_avalon_writeresponsevalid), //      conduit_end.export
		.o_avalon_response           (o_avalon_response)            //                 .export
	);

endmodule
