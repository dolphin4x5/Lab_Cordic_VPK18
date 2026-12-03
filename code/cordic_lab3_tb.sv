`timescale 1ns / 1ps

module cordic_lab3_tb;

  localparam int MEM_DEPTH = 24;
  localparam logic [4:0] NUM_ITERATIONS = 5'd16;

  localparam logic [5:0] VERSION_ADDR = 6'h00;
  localparam logic [5:0] CONTROL_ADDR = 6'h04;
  localparam logic [5:0] STATUS_ADDR  = 6'h08;
  localparam logic [5:0] INPUT_ADDR   = 6'h12;
  localparam logic [5:0] MEMORY_ADDR  = 6'h16;
  localparam logic [5:0] OUTPUT_ADDR  = 6'h20;
  localparam logic [5:0] ITER_ADDR    = 6'h24;
  localparam logic [5:0] ERRORS_ADDR  = 6'h28;
  localparam logic [1:0] OKAY         = 2'b00;
  localparam logic [1:0] SLVERR       = 2'b10;

  logic        clk;
  logic        rst_n;
  logic [5:0]  address;
  logic        read_req;
  logic        write_req;
  logic [31:0] write_data;
  logic [3:0]  byte_enable;
  logic        wait_request;
  logic [31:0] read_data;
  logic        read_valid;
  logic        write_response_valid;
  logic [1:0]  response;

  logic [16:0] input_words      [0:MEM_DEPTH-1];
  logic [15:0] expected_results [0:MEM_DEPTH-1];
  logic [16:0] reference_word;
  logic [15:0] reference_result;
  logic        reference_valid_in;
  logic        reference_valid_out;
  int          reference_count;

  cordic_lab3_top #(
    .MEM_DEPTH ( MEM_DEPTH )
  ) dut (
    .i_clk               ( clk                  ),
    .i_rst_n             ( rst_n                ),

    .i_address           ( address              ),
    .i_read              ( read_req             ),
    .i_write             ( write_req            ),
    .i_writedata         ( write_data           ),
    .i_byteenable        ( byte_enable          ),
    .o_waitrequest       ( wait_request         ),

    .o_readdata          ( read_data            ),
    .o_readdatavalid     ( read_valid           ),
    .o_writeresponsevalid ( write_response_valid ),
    .o_response          ( response             )
  );

  // Compare the Avalon path against the same pipeline used in Lab2.
  cordic_pipeline reference_inst (
    .i_clk      ( clk                 ),
    .i_rst      ( !rst_n              ),

    .i_valid    ( reference_valid_in  ),
    .i_sel      ( reference_word[16]  ),
    .i_angle    ( reference_word[15:0]),
    .i_iter_sel ( NUM_ITERATIONS      ),

    .o_valid    ( reference_valid_out ),
    .o_result   ( reference_result    )
  );

  initial clk = 1'b0;
  always #5 clk = !clk;

  always @( posedge clk ) begin
    if( !rst_n ) begin
      reference_count = 0;
    end else if( reference_valid_out ) begin
      if( ( reference_count >= MEM_DEPTH ) || ( ^reference_result === 1'bx ) )
        $fatal(1, "Invalid reference output at word %0d", reference_count + 1);
      expected_results[reference_count] = reference_result;
      reference_count = reference_count + 1;
    end
  end

  task automatic build_reference;
    for( int word_idx = 0; word_idx < MEM_DEPTH; word_idx++ ) begin
      @( negedge clk );
      reference_valid_in = 1'b1;
      reference_word     = input_words[word_idx];
    end

    @( negedge clk );
    reference_valid_in = 1'b0;
    wait( reference_count == MEM_DEPTH );
  endtask

  task automatic write_reg(
    input logic [5:0]  i_addr,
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
    input  logic [5:0]  i_addr,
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
    input logic [5:0]  i_addr,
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
    input int   i_word_idx,
    input logic i_print
  );
    logic [31:0] value;

    write_reg( MEMORY_ADDR, 32'd1, 4'b1111, OKAY );
    read_reg( OUTPUT_ADDR, OKAY, value );
    if( value !== { 16'b0, expected_results[i_word_idx] } )
      $fatal(1, "Word %0d (input 0x%05h): got 0x%08h, expected 0x0000%04h",
             i_word_idx + 1, input_words[i_word_idx], value,
             expected_results[i_word_idx]);

    if( i_print )
      $display("Result %0d: input=0x%05h raw=0x%04h (%6d) real=%0.4f",
               i_word_idx + 1, input_words[i_word_idx], value[15:0],
               $signed(value[15:0]), $itor($signed(value[15:0])) / 16384.0);

    expect_reg( OUTPUT_ADDR, value );
  endtask

  initial begin
    logic [31:0] unused_data;

    rst_n              = 1'b0;
    address            = '0;
    read_req           = 1'b0;
    write_req          = 1'b0;
    write_data         = '0;
    byte_enable        = '0;
    reference_word     = '0;
    reference_valid_in = 1'b0;

    $readmemh( "../code/memfile.dat", input_words );
    for( int word_idx = 0; word_idx < MEM_DEPTH; word_idx++ ) begin
      if( ^input_words[word_idx] === 1'bx )
        $fatal(1, "Missing or invalid memfile.dat word %0d", word_idx + 1);
    end

    repeat( 3 ) @( negedge clk );
    rst_n = 1'b1;
    build_reference();

    expect_reg( VERSION_ADDR, 32'h0001_0000 );
    expect_reg( STATUS_ADDR, 32'd4 );
    expect_reg( ITER_ADDR, 32'd16 );
    write_reg( VERSION_ADDR, 32'd0, 4'b1111, SLVERR );
    read_reg( 6'h14, SLVERR, unused_data );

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

    // Start can process a subset of the input file.
    load_word( input_words[0] );
    load_word( input_words[1] );
    write_reg( CONTROL_ADDR, 32'd1, 4'b1111, OKAY );
    expect_reg( STATUS_ADDR, 32'd2 );
    wait_done();
    expect_result( 0, 1'b0 );
    expect_reg( STATUS_ADDR, 32'd1 );
    expect_result( 1, 1'b0 );
    expect_reg( STATUS_ADDR, 32'd4 );

    for( int word_idx = 0; word_idx < MEM_DEPTH; word_idx++ )
      load_word( input_words[word_idx] );

    // An extra write is rejected and must not overwrite the file data.
    load_word( input_words[MEM_DEPTH-1] );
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
      expect_result( word_idx, 1'b1 );
    expect_reg( STATUS_ADDR, 32'd4 );

    load_word( input_words[MEM_DEPTH-1] );
    write_reg( CONTROL_ADDR, 32'd1, 4'b1111, OKAY );
    write_reg( CONTROL_ADDR, 32'd2, 4'b1111, OKAY );
    repeat( 24 ) @( posedge clk );
    expect_reg( ERRORS_ADDR, 32'd0 );
    expect_reg( OUTPUT_ADDR, 32'd0 );
    expect_reg( STATUS_ADDR, 32'd4 );

    load_word( input_words[MEM_DEPTH-1] );
    write_reg( CONTROL_ADDR, 32'd1, 4'b1111, OKAY );
    wait_done();
    expect_result( MEM_DEPTH-1, 1'b0 );
    expect_reg( STATUS_ADDR, 32'd4 );

    $display("PASS: Lab3 Avalon-MM register map and CORDIC batches");
    $stop;
  end

  initial begin
    #100000;
    $fatal(1, "Simulation timeout");
  end

endmodule
