`timescale 1ns / 1ps

module cordic_pipeline_tb;

  localparam int LATENCY = 16;
  localparam int VECTOR_COUNT = 24;

  logic        clk;
  logic        rst;
  logic        srst;
  logic        valid_in;
  logic        select_cos;
  logic [15:0] angle;
  logic [4:0]  iterations;
  logic        valid_out;
  logic [15:0] result;
  logic        passed;

  logic   expected_valid [0:LATENCY];
  integer expected_value [0:LATENCY];
  integer allowed_error  [0:LATENCY];
  integer sample_id      [0:LATENCY];
  integer reference_out;
  integer checked;
  integer max_error;

  cordic_pipeline dut (
    .i_clk      ( clk        ),
    .i_rst      ( rst        ),
    .i_srst     ( srst       ),
    .i_valid    ( valid_in   ),
    .i_sel      ( select_cos ),
    .i_angle    ( angle      ),
    .i_iter_sel ( iterations ),
    .o_valid    ( valid_out  ),
    .o_result   ( result     )
  );

  initial clk = 1'b0;
  always #5 clk = !clk;

  task automatic check_cycle(
    input logic        i_valid,
    input logic [16:0] i_word,
    input int          i_iterations,
    input int          i_expected,
    input int          i_tolerance,
    input int          i_sample
  );
    int error;
    int actual;

    @( negedge clk );
    valid_in   = i_valid;
    select_cos = i_word[16];
    angle      = i_word[15:0];
    iterations = i_iterations[4:0];

    @( posedge clk );
    #1;
    for( int index = LATENCY; index > 0; index-- ) begin
      expected_valid[index] = expected_valid[index-1];
      expected_value[index] = expected_value[index-1];
      allowed_error[index]  = allowed_error[index-1];
      sample_id[index]      = sample_id[index-1];
    end
    expected_valid[0] = i_valid;
    expected_value[0] = i_expected;
    allowed_error[0]  = i_tolerance;
    sample_id[0]      = i_sample;

    if( valid_out !== expected_valid[LATENCY] )
      $fatal(1, "Incorrect valid timing at %0t", $time);

    if( valid_out ) begin
      if( ^result === 1'bx )
        $fatal(1, "Unknown result at %0t", $time);
      actual        = int'( $signed( result ) );
      reference_out = expected_value[LATENCY];
      error         = actual - reference_out;
      if( error < 0 )
        error = -error;
      if( error > allowed_error[LATENCY] )
        $fatal(1, "Sample %0d: actual %0d, reference %0d, absolute error %0d",
               sample_id[LATENCY], actual, reference_out, error);
      if( error > max_error )
        max_error = error;
      $display("SAMPLE %0d %0t %0d %0d %0d", sample_id[LATENCY], $time,
               actual, reference_out, error);
      checked++;
    end
  endtask

  initial begin
    int          vectors;
    int          parsed;
    int          count;
    int          iter_count;
    int          expected;
    int          tolerance;
    logic [16:0] word_data;

    $timeformat(-9, 0, " ns", 0);
    rst          = 1'b1;
    srst         = 1'b0;
    valid_in     = 1'b0;
    select_cos   = 1'b0;
    angle        = '0;
    iterations   = '0;
    passed       = 1'b0;
    checked      = 0;
    max_error    = 0;
    count        = 0;
    for( int index = 0; index <= LATENCY; index++ )
      expected_valid[index] = 1'b0;

    vectors = $fopen("cordic_vectors.dat", "r");
    if( vectors == 0 )
      $fatal(1, "Generate cordic_vectors.dat using cordic_reference.py");

    repeat( 3 ) @( negedge clk );
    rst = 1'b0;

    // Cancel an in-flight sample and check that all stale valid bits clear.
    @( negedge clk );
    valid_in   = 1'b1;
    iterations = 5'd16;
    @( negedge clk );
    valid_in = 1'b0;
    srst     = 1'b1;
    @( negedge clk );
    srst = 1'b0;
    repeat( LATENCY + 1 )
      check_cycle( 1'b0, '0, 0, 0, 0, 0 );

    for( int index = 0; index < VECTOR_COUNT; index++ ) begin
      parsed = $fscanf(vectors, "%h %d %d %d", word_data, iter_count, expected, tolerance);
      if( ( parsed != 4 ) || ( iter_count != 16 ) )
        $fatal(1, "Invalid reference vector %0d", index);
      check_cycle( 1'b1, word_data, iter_count, expected, tolerance, index );
      count++;
    end
    if( $fscanf(vectors, "%h", word_data) == 1 )
      $fatal(1, "Unexpected extra reference vectors");
    $fclose(vectors);

    repeat( LATENCY + 1 )
      check_cycle( 1'b0, '0, 0, 0, 0, 0 );
    if( checked != count )
      $fatal(1, "Checked %0d results, expected %0d", checked, count);
    $display("PASS: %0d results, latency %0d clocks, max error N=16:%0d Q14 LSB",
             checked, LATENCY, max_error);
    passed = 1'b1;
  end

  initial begin
    wait( passed );
    $stop;
  end

  initial begin
    #10000;
    $fatal(1, "Simulation timeout");
  end

endmodule
