`timescale 1ns / 1ps

interface avalon_mm_intf #(
  parameter int DATA_WIDTH = 32,
  parameter int ADDR_WIDTH = 16
)();
  logic                      read;
  logic                      write;
  logic [ADDR_WIDTH-1:0]     address;
  logic [DATA_WIDTH-1:0]     writedata;
  logic [DATA_WIDTH/8-1:0]   byteenable;
  logic                      waitrequest;

  logic                      readdatavalid;
  logic                      writeresponsevalid;
  logic [DATA_WIDTH-1:0]     readdata;
  logic [1:0]                response;

  modport host (
    output read, write, address, writedata, byteenable,
    input  waitrequest, readdatavalid, writeresponsevalid, readdata, response
  );

  modport agent (
    input  read, write, address, writedata, byteenable,
    output waitrequest, readdatavalid, writeresponsevalid, readdata, response
  );
endinterface
