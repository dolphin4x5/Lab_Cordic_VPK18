`timescale 1ns / 1ps

module cordic_pipeline #(
  parameter int MAX_ITERATIONS = 16
)(
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_srst,

  input  logic        i_valid,
  input  logic        i_sel,
  input  logic [15:0] i_angle,
  input  logic [4:0]  i_iter_sel,

  output logic        o_valid,
  output logic [15:0] o_result
);

  localparam logic signed [15:0] CORDIC_K = 16'h26DD;

  logic signed [15:0] z_in;
  logic        [1:0]  quadrant;

  logic signed [15:0] x_pipe     [0:MAX_ITERATIONS];
  logic signed [15:0] y_pipe     [0:MAX_ITERATIONS];
  logic signed [15:0] z_pipe     [0:MAX_ITERATIONS];
  logic        [1:0]  quad_pipe  [0:MAX_ITERATIONS];
  logic               sel_pipe   [0:MAX_ITERATIONS];
  logic        [4:0]  iter_pipe  [0:MAX_ITERATIONS-1];
  logic               valid_pipe [0:MAX_ITERATIONS];

  logic signed [15:0] x_final;
  logic signed [15:0] y_final;
  logic        [1:0]  final_quad;
  logic               final_sel;

  logic signed [15:0] sin_result;
  logic signed [15:0] cos_result;

  // Decode the octants of the angle modulo one turn.
  always_comb begin
    logic signed [15:0] angle_wrapped;
    angle_wrapped = {i_angle[14], i_angle[14:0]};

    case (i_angle[14:12])
      3'd0, 3'd7: begin
        quadrant = 2'd0;
        z_in = angle_wrapped;
      end
      3'd1, 3'd2: begin
        quadrant = 2'd1;
        z_in = angle_wrapped - 16'sd8192;
      end
      3'd3: begin
        quadrant = 2'd2;
        z_in = angle_wrapped - 16'sd16384;
      end
      3'd4: begin
        quadrant = 2'd2;
        z_in = angle_wrapped + 16'sd16384;
      end
      3'd5, 3'd6: begin
        quadrant = 2'd3;
        z_in = angle_wrapped + 16'sd8192;
      end
      default: begin
        quadrant = 'x;
        z_in = 'x;
      end
    endcase
  end

  assign x_pipe[0] = CORDIC_K;
  assign y_pipe[0] = '0;

  // Only valid bits need reset. Every valid sample overwrites its data.
  always_ff @( posedge i_clk )
    z_pipe[0] <= z_in;

  always_ff @( posedge i_clk )
    quad_pipe[0] <= quadrant;

  always_ff @( posedge i_clk )
    sel_pipe[0] <= i_sel;

  always_ff @( posedge i_clk )
    iter_pipe[0] <= i_iter_sel;

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      valid_pipe[0] <= 1'b0;
    else
      valid_pipe[0] <= i_valid && !i_srst;
  end

  genvar stage_idx;
  generate
    for( stage_idx = 0; stage_idx < MAX_ITERATIONS; stage_idx = stage_idx + 1 ) begin : gen_stages
      localparam logic [4:0] ITERATION_INDEX = 5'(stage_idx);
      logic signed [15:0] x_next, y_next, z_next;

      cordic_iteration #(
        .STAGE_INDEX ( stage_idx )
      ) iteration_inst (
        .i_active ( ITERATION_INDEX < iter_pipe[stage_idx] ),
        .i_x      ( x_pipe[stage_idx]                      ),
        .i_y      ( y_pipe[stage_idx]                      ),
        .i_z      ( z_pipe[stage_idx]                      ),
        .o_x      ( x_next                                 ),
        .o_y      ( y_next                                 ),
        .o_z      ( z_next                                 )
      );

      always_ff @( posedge i_clk )
        x_pipe[stage_idx + 1] <= x_next;

      always_ff @( posedge i_clk )
        y_pipe[stage_idx + 1] <= y_next;

      always_ff @( posedge i_clk )
        z_pipe[stage_idx + 1] <= z_next;

      always_ff @( posedge i_clk )
        quad_pipe[stage_idx + 1] <= quad_pipe[stage_idx];

      always_ff @( posedge i_clk )
        sel_pipe[stage_idx + 1] <= sel_pipe[stage_idx];

      if( stage_idx + 1 < MAX_ITERATIONS ) begin : gen_iterations
        always_ff @( posedge i_clk )
          iter_pipe[stage_idx + 1] <= iter_pipe[stage_idx];
      end

      always_ff @( posedge i_clk or posedge i_rst ) begin
        if( i_rst )
          valid_pipe[stage_idx + 1] <= 1'b0;
        else
          valid_pipe[stage_idx + 1] <= valid_pipe[stage_idx] && !i_srst;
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

      2'd1: begin
        sin_result = x_final;
        cos_result = -y_final;
      end

      2'd2: begin
        sin_result = -y_final;
        cos_result = -x_final;
      end

      2'd3: begin
        sin_result = -x_final;
        cos_result = y_final;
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

