`timescale 1ns / 1ps

module cordic_lab3_tb;

  localparam int MEM_DEPTH = 24;
  localparam logic [4:0] NUM_ITERATIONS = 5'd16;
  localparam real PI = 3.141592653589793;
  localparam real Q14_SCALE = 16384.0;
  localparam int FULL_PRECISION_TOLERANCE = 32;

  localparam logic [15:0] VERSION_ADDR = 16'h00;
  localparam logic [15:0] CONTROL_ADDR = 16'h04;
  localparam logic [15:0] STATUS_ADDR  = 16'h08;
  localparam logic [15:0] INPUT_ADDR   = 16'h12;
  localparam logic [15:0] MEMORY_ADDR  = 16'h16;
  localparam logic [15:0] OUTPUT_ADDR  = 16'h20;
  localparam logic [15:0] ITER_ADDR    = 16'h24;
  localparam logic [15:0] ERRORS_ADDR  = 16'h28;
  localparam logic [1:0] OKAY         = 2'b00;
  localparam logic [1:0] SLVERR       = 2'b10;

  logic        clk;
  logic        rst;
  logic [15:0]  address;
  logic        read_req;
  logic        write_req;
  logic [31:0] write_data;
  logic [3:0]  byte_enable;
  logic        wait_request;
  logic [31:0] read_data;
  logic        read_valid;
  logic        write_response_valid;
  logic [1:0]  response;

  logic [16:0] input_words    [0:MEM_DEPTH-1];

  cordic_lab3_top #(
    .MEM_DEPTH ( MEM_DEPTH )
  ) dut (
    .i_clk                      ( clk                  ),
    .i_rst                      ( rst                  ),

    .i_avalon_address           ( address              ),
    .i_avalon_read              ( read_req             ),
    .i_avalon_write             ( write_req            ),
    .i_avalon_writedata         ( write_data           ),
    .i_avalon_byteenable        ( byte_enable          ),
    .o_avalon_waitrequest       ( wait_request         ),

    .o_avalon_readdata          ( read_data            ),
    .o_avalon_readdatavalid     ( read_valid           ),
    .o_avalon_writeresponsevalid ( write_response_valid ),
    .o_avalon_response          ( response             )
  );

  initial clk = 1'b0;
  always #5 clk = !clk;

  function automatic int reference_q14( input logic [16:0] i_word );
    real radians;
    real scaled;

    radians = $itor($signed(i_word[15:0])) * PI / Q14_SCALE;
    scaled  = ( ( i_word[16] ) ? ( $cos(radians) ) : ( $sin(radians) ) ) * Q14_SCALE;
    return $rtoi( ( scaled < 0.0 ) ? ( scaled - 0.5 ) : ( scaled + 0.5 ) );
  endfunction

  task automatic write_reg(
    input logic [15:0]  i_addr,
    input logic [31:0] i_value,
    input logic [3:0]  i_mask,
    input logic [1:0]  i_expected_response
  );
    @( negedge clk );
    address     = i_addr;
    write_data  = i_value;
    byte_enable = i_mask;
    write_req   = 1'b1;

    do begin
      @( posedge clk );
    end while( wait_request );

    @( negedge clk );
    write_req = 1'b0;

    do begin
      @( posedge clk );
    end while( !write_response_valid );

    if( response !== i_expected_response )
      $fatal(1, "Write at %h returned response %b", i_addr, response);
  endtask

  task automatic read_reg(
    input  logic [15:0]  i_addr,
    input  logic [1:0]  i_expected_response,
    output logic [31:0] o_value
  );
    @( negedge clk );
    address     = i_addr;
    byte_enable = 4'b1111;
    read_req    = 1'b1;

    do begin
      @( posedge clk );
    end while( wait_request );

    @( negedge clk );
    read_req = 1'b0;

    do begin
      @( posedge clk );
    end while( !read_valid );

    if( response !== i_expected_response )
      $fatal(1, "Read at %h returned response %b", i_addr, response);
    o_value = read_data;
  endtask

  task automatic expect_reg(
    input logic [15:0]  i_addr,
    input logic [31:0] i_value
  );
    logic [31:0] value;

    read_reg( i_addr, OKAY, value );
    if( value !== i_value )
      $fatal(1, "Read at %h returned %h, expected %h", i_addr, value, i_value);
  endtask

  task automatic load_word( input logic [16:0] i_word );
    write_reg( INPUT_ADDR, { 15'b0, i_word }, 4'b1111, OKAY );
    write_reg( MEMORY_ADDR, 32'd2, 4'b1111, OKAY );
  endtask

  task automatic wait_done;
    logic [31:0] value;
    value = '0;
    for( int attempt = 0; ( attempt < 64 ) && ( value != 32'd1 ); attempt++ )
      read_reg( STATUS_ADDR, OKAY, value );
    if( value !== 32'd1 )
      $fatal(1, "CORDIC did not finish");
  endtask

  task automatic expect_result(
    input logic [16:0] i_word
  );
    logic [31:0] value;
    int          expected;
    int          error;

    write_reg( MEMORY_ADDR, 32'd1, 4'b1111, OKAY );
    read_reg( OUTPUT_ADDR, OKAY, value );
    expected = reference_q14( i_word );
    error    = int'($signed(value[15:0])) - expected;
    if( ( ^value === 1'bx ) || ( value[31:16] !== 16'b0 ) ||
        ( error < -FULL_PRECISION_TOLERANCE ) || ( error > FULL_PRECISION_TOLERANCE ) )
      $fatal(1, "Input 0x%05h: got 0x%08h (Q14 %0d), expected Q14 %0d +/- %0d",
             i_word, value, $signed(value[15:0]), expected, FULL_PRECISION_TOLERANCE);

    $display("Result: input=0x%05h raw=0x%04h (%6d) real=%0.4f expected_q14=%0d",
               i_word, value[15:0], $signed(value[15:0]),
               $itor($signed(value[15:0])) / Q14_SCALE, expected);

    expect_reg( OUTPUT_ADDR, value );
  endtask

  initial begin
    logic [31:0] unused_data;

    rst                = 1'b1;
    address            = '0;
    read_req           = 1'b0;
    write_req          = 1'b0;
    write_data         = '0;
    byte_enable        = '0;

    $readmemh( "../code/memfile.dat", input_words );
    for( int word_idx = 0; word_idx < MEM_DEPTH; word_idx++ ) begin
      if( ^input_words[word_idx] === 1'bx )
        $fatal(1, "Missing or invalid memfile.dat word %0d", word_idx + 1);
    end

    repeat( 3 ) @( negedge clk );
    rst = 1'b0;

    expect_reg( VERSION_ADDR, 32'h0001_0000 );
    expect_reg( STATUS_ADDR, 32'd4 );
    expect_reg( ITER_ADDR, 32'd16 );
    write_reg( VERSION_ADDR, 32'd0, 4'b1111, SLVERR );
    read_reg( 16'h14, SLVERR, unused_data );
    read_reg( 16'h0100, SLVERR, unused_data );
    write_reg( 16'h0112, 32'h0001_ffff, 4'b1111, SLVERR );
    expect_reg( INPUT_ADDR, 32'd0 );

    // Both halves of the input word use a single Avalon write.
    write_reg( INPUT_ADDR, 32'hfffe_1234, 4'b1111, OKAY );
    expect_reg( INPUT_ADDR, 32'h0000_1234 );
    write_reg( INPUT_ADDR, 32'h0001_0000, 4'b0100, OKAY );
    expect_reg( INPUT_ADDR, 32'h0001_1234 );
    write_reg( CONTROL_ADDR, 32'd1, 4'b1111, OKAY );
    expect_reg( STATUS_ADDR, 32'd1 );
    write_reg( MEMORY_ADDR, 32'd1, 4'b1111, OKAY );
    expect_reg( ERRORS_ADDR, 32'd2 );
    write_reg( ERRORS_ADDR, 32'd2, 4'b1111, OKAY );
    expect_reg( ERRORS_ADDR, 32'd0 );

    // Load the complete batch before starting CORDIC.
    for( int word_idx = 0; word_idx < MEM_DEPTH; word_idx++ )
      load_word( input_words[word_idx] );

    // An extra write is rejected and must not overwrite the file data.
    load_word( 17'h1c000 );
    expect_reg( ERRORS_ADDR, 32'd8 );
    write_reg( CONTROL_ADDR, 32'd3, 4'b1111, OKAY );
    write_reg( ITER_ADDR, 32'd3, 4'b1111, OKAY );
    write_reg( CONTROL_ADDR, 32'd1, 4'b1111, OKAY );
    expect_reg( ERRORS_ADDR, 32'd13 );
    expect_reg( STATUS_ADDR, 32'd4 );
    write_reg( ERRORS_ADDR, 32'd5, 4'b1111, OKAY );
    expect_reg( ERRORS_ADDR, 32'd8 );
    write_reg( ITER_ADDR, { 27'b0, NUM_ITERATIONS }, 4'b1111, OKAY );
    write_reg( CONTROL_ADDR, 32'd1, 4'b1111, OKAY );
    wait_done();
    $display("CORDIC results for memfile.dat (%0d words)", MEM_DEPTH);
    for( int word_idx = 0; word_idx < MEM_DEPTH; word_idx++ )
      expect_result( input_words[word_idx] );
    expect_reg( STATUS_ADDR, 32'd4 );

    // Check the empty FIFO and reset after completing the 24-word batch.
    write_reg( MEMORY_ADDR, 32'd1, 4'b1111, OKAY );
    expect_reg( ERRORS_ADDR, 32'd10 );
    write_reg( ERRORS_ADDR, 32'd10, 4'b1111, OKAY );
    expect_reg( ERRORS_ADDR, 32'd0 );
    write_reg( CONTROL_ADDR, 32'd2, 4'b1111, OKAY );
    expect_reg( OUTPUT_ADDR, 32'd0 );
    expect_reg( STATUS_ADDR, 32'd4 );
    expect_reg( ITER_ADDR, 32'd16 );

    $display("PASS: Lab3 Avalon-MM register map and CORDIC batches");
    $stop;
  end

  initial begin
    #100000;
    $fatal(1, "Simulation timeout");
  end

endmodule
