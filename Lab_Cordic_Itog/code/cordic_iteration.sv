`timescale 1ns / 1ps

module cordic_iteration #(parameter int STAGE_INDEX = 0)(
  input  logic               i_active,
  input  logic signed [15:0] i_x,
  input  logic signed [15:0] i_y,
  input  logic signed [15:0] i_z,
  output logic signed [15:0] o_x,
  output logic signed [15:0] o_y,
  output logic signed [15:0] o_z
);

  // Return atan(2**-stage_idx) / pi in Q2.14.
  function automatic logic signed [15:0] atan_value( input int stage_idx );
    case( stage_idx )
      0:       atan_value = 16'sd4096;
      1:       atan_value = 16'sd2418;
      2:       atan_value = 16'sd1277;
      3:       atan_value = 16'sd649;
      4:       atan_value = 16'sd326;
      5:       atan_value = 16'sd163;
      6:       atan_value = 16'sd81;
      7:       atan_value = 16'sd41;
      8:       atan_value = 16'sd20;
      9:       atan_value = 16'sd10;
      10:      atan_value = 16'sd5;
      11:      atan_value = 16'sd3;
      12, 13:  atan_value = 16'sd1;
      default: atan_value = 16'sd0;
    endcase
  endfunction

  localparam logic signed [15:0] ATAN_STEP = atan_value(STAGE_INDEX);
  logic signed [15:0] x_shift, y_shift;
  assign x_shift = i_x >>> STAGE_INDEX;
  assign y_shift = i_y >>> STAGE_INDEX;

  always_comb begin
    if (!i_active) begin
      o_x = i_x;
      o_y = i_y;
      o_z = i_z;
    end else if (!i_z[15]) begin
      o_x = i_x - y_shift;
      o_y = i_y + x_shift;
      o_z = i_z - ATAN_STEP;
    end else begin
      o_x = i_x + y_shift;
      o_y = i_y - x_shift;
      o_z = i_z + ATAN_STEP;
    end
  end
endmodule
