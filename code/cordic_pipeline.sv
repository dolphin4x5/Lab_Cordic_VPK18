`timescale 1ns / 1ps

module cordic_pipeline #(
  parameter int MAX_ITERATIONS = 16
)(
  input  logic        i_clk,
  input  logic        i_rst,

  input  logic        i_valid,
  input  logic        i_sel,
  input  logic [15:0] i_angle,
  input  logic [4:0]  i_iter_sel,

  output logic        o_valid,
  output logic [15:0] o_result
);

  localparam logic signed [15:0] CORDIC_K = 16'h26DD;

  logic signed [15:0] x_in;
  logic signed [15:0] y_in;
  logic signed [15:0] z_in;
  logic        [1:0]  quadrant;

  logic signed [15:0] x_pipe     [0:MAX_ITERATIONS];
  logic signed [15:0] y_pipe     [0:MAX_ITERATIONS];
  logic signed [15:0] z_pipe     [0:MAX_ITERATIONS];
  logic        [1:0]  quad_pipe  [0:MAX_ITERATIONS];
  logic               sel_pipe   [0:MAX_ITERATIONS];
  logic               valid_pipe [0:MAX_ITERATIONS];

  logic signed [15:0] x_final;
  logic signed [15:0] y_final;
  logic        [1:0]  final_quad;
  logic               final_sel;

  logic signed [15:0] sin_result;
  logic signed [15:0] cos_result;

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

  // Reduce the angle to the interval from -45 to +45 degrees.
  always_comb begin
    logic signed [16:0] angle_ext;

    angle_ext = { i_angle[15], i_angle };

    if( angle_ext >= 0 ) begin
      if( angle_ext >= 17'sd12288 ) begin
        quadrant = 2'd3;
        z_in     = angle_ext - 17'sd16384;
      end else if( angle_ext >= 17'sd8192 ) begin
        quadrant = 2'd2;
        z_in     = angle_ext - 17'sd8192;
      end else if( angle_ext >= 17'sd4096 ) begin
        quadrant = 2'd1;
        z_in     = angle_ext - 17'sd8192;
      end else begin
        quadrant = 2'd0;
        z_in     = angle_ext;
      end
    end else begin
      if( angle_ext <= -17'sd12288 ) begin
        quadrant = 2'd0;
        z_in     = angle_ext + 17'sd16384;
      end else if( angle_ext <= -17'sd8192 ) begin
        quadrant = 2'd1;
        z_in     = angle_ext + 17'sd8192;
      end else if( angle_ext <= -17'sd4096 ) begin
        quadrant = 2'd2;
        z_in     = angle_ext + 17'sd8192;
      end else begin
        quadrant = 2'd3;
        z_in     = angle_ext;
      end
    end

    if( z_in > 16'sd4096 )
      z_in = 16'sd4096;
    else if( z_in < -16'sd4096 )
      z_in = -16'sd4096;
  end

  assign x_in = CORDIC_K;
  assign y_in = 16'sd0;

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst ) begin
      x_pipe[0]     <= '0;
      y_pipe[0]     <= '0;
      z_pipe[0]     <= '0;
      quad_pipe[0]  <= '0;
      sel_pipe[0]   <= '0;
      valid_pipe[0] <= '0;
    end else begin
      x_pipe[0]     <= x_in;
      y_pipe[0]     <= y_in;
      z_pipe[0]     <= z_in;
      quad_pipe[0]  <= quadrant;
      sel_pipe[0]   <= i_sel;
      valid_pipe[0] <= i_valid;
    end
  end

  genvar stage_idx;
  generate
    for( stage_idx = 0; stage_idx < MAX_ITERATIONS; stage_idx = stage_idx + 1 ) begin : gen_stages
      localparam logic signed [15:0] ATAN_STEP = atan_value( stage_idx );

      logic signed [15:0] x_next;
      logic signed [15:0] y_next;
      logic signed [15:0] z_next;

      logic signed [15:0] x_shift;
      logic signed [15:0] y_shift;
      logic               sign_z;
      logic               stage_active;

      assign x_shift      = x_pipe[stage_idx] >>> stage_idx;
      assign y_shift      = y_pipe[stage_idx] >>> stage_idx;
      assign sign_z       = z_pipe[stage_idx][15];
      assign stage_active = ( stage_idx < i_iter_sel );

      always_comb begin
        if( !stage_active ) begin
          x_next = x_pipe[stage_idx];
          y_next = y_pipe[stage_idx];
          z_next = z_pipe[stage_idx];
        end else if( !sign_z ) begin
          x_next = x_pipe[stage_idx] - y_shift;
          y_next = y_pipe[stage_idx] + x_shift;
          z_next = z_pipe[stage_idx] - ATAN_STEP;
        end else begin
          x_next = x_pipe[stage_idx] + y_shift;
          y_next = y_pipe[stage_idx] - x_shift;
          z_next = z_pipe[stage_idx] + ATAN_STEP;
        end
      end

      always_ff @( posedge i_clk or posedge i_rst ) begin
        if( i_rst ) begin
          x_pipe[stage_idx + 1]     <= '0;
          y_pipe[stage_idx + 1]     <= '0;
          z_pipe[stage_idx + 1]     <= '0;
          quad_pipe[stage_idx + 1]  <= '0;
          sel_pipe[stage_idx + 1]   <= '0;
          valid_pipe[stage_idx + 1] <= '0;
        end else begin
          x_pipe[stage_idx + 1]     <= x_next;
          y_pipe[stage_idx + 1]     <= y_next;
          z_pipe[stage_idx + 1]     <= z_next;
          quad_pipe[stage_idx + 1]  <= quad_pipe[stage_idx];
          sel_pipe[stage_idx + 1]   <= sel_pipe[stage_idx];
          valid_pipe[stage_idx + 1] <= valid_pipe[stage_idx];
        end
      end
    end
  endgenerate

  assign x_final    = x_pipe[MAX_ITERATIONS];
  assign y_final    = y_pipe[MAX_ITERATIONS];
  assign final_quad = quad_pipe[MAX_ITERATIONS];
  assign final_sel  = sel_pipe[MAX_ITERATIONS];

  always_comb begin
    case( final_quad )
      2'd0: begin
        sin_result = y_final;
        cos_result = x_final;
      end

      2'd1, 2'd2: begin
        sin_result = x_final;
        cos_result = -y_final;
      end

      2'd3: begin
        sin_result = -y_final;
        cos_result = -x_final;
      end

      default: begin
        sin_result = '0;
        cos_result = '0;
      end
    endcase
  end

  assign o_result = ( final_sel == 1'b0 ) ? ( sin_result ) : ( cos_result );
  assign o_valid  = valid_pipe[MAX_ITERATIONS];

endmodule
