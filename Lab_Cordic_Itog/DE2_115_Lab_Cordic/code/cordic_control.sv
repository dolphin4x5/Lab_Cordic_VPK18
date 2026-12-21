`timescale 1ns / 1ps

module cordic_control #(
  parameter int MEM_DEPTH  = 24,
  parameter int ADDR_WIDTH = ( MEM_DEPTH > 1 ) ? ( $clog2( MEM_DEPTH ) ) : ( 1 )
)(
  input  logic                  i_clk,
  input  logic                  i_rst,
  input  logic                  i_srst,

  input  logic                  i_start,
  input  logic                  i_write_word,
  input  logic                  i_read_word,
  input  logic [4:0]            i_iterations,
  input  logic                  i_pipe_valid_out,
  input  logic                  i_fifo_full,
  input  logic                  i_fifo_empty,

  output logic                  o_store_word,
  output logic                  o_fetch_word,
  output logic                  o_push_result,
  output logic                  o_pop_result,
  output logic [ADDR_WIDTH-1:0] o_wr_addr,
  output logic [ADDR_WIDTH-1:0] o_rd_addr,
  output logic [4:0]            o_iterations,
  output logic [2:0]            o_status,
  output logic                  o_invalid_state,
  output logic                  o_bad_iterations,
  output logic                  o_input_full
);

  localparam int COUNT_WIDTH = ADDR_WIDTH + 1;
  localparam logic [4:0] MIN_ITERATIONS = 5'd4;
  localparam logic [4:0] MAX_ITERATIONS = 5'd16;
  localparam logic [2:0] STATUS_READY = 3'b100;
  localparam logic [2:0] STATUS_BUSY  = 3'b010;
  localparam logic [2:0] STATUS_DONE  = 3'b001;

  typedef enum logic [1:0] {
    READY_S,
    FEED_S,
    WAIT_S,
    DONE_S
  } state_t;

  state_t state;
  state_t next_state;

  logic [COUNT_WIDTH-1:0] input_count;
  logic [COUNT_WIDTH-1:0] feed_count;
  logic [COUNT_WIDTH-1:0] result_count;

  logic        can_load;
  logic        start_batch;

  assign can_load         = ( state == READY_S ) ||
                            ( ( state == DONE_S ) && ( result_count == 0 ) );
  assign o_bad_iterations = i_start && can_load &&
                            ( ( i_iterations < MIN_ITERATIONS ) ||
                              ( i_iterations > MAX_ITERATIONS ) );
  assign o_input_full     = i_write_word && can_load && ( input_count == MEM_DEPTH );
  assign o_invalid_state  = ( ( i_start || i_write_word ) && ( !can_load ) ) ||
                            ( i_read_word && ( ( state != DONE_S ) || i_fifo_empty ) );

  assign start_batch = i_start && can_load && ( !o_bad_iterations );
  assign o_store_word  = i_write_word && can_load && ( !o_input_full );
  assign o_fetch_word  = ( state == FEED_S );
  assign o_push_result = i_pipe_valid_out && ( !i_fifo_full );
  assign o_pop_result  = i_read_word && ( state == DONE_S ) && ( !i_fifo_empty );

  assign o_status = ( state == READY_S ) ? ( STATUS_READY ) :
                    ( state == DONE_S )  ? ( STATUS_DONE )  : ( STATUS_BUSY );

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      state <= READY_S;
    else if( i_srst )
      state <= READY_S;
    else
      state <= next_state;
  end

  always_comb begin
    next_state = state;

    case( state )
      READY_S, DONE_S: begin
        if( start_batch ) begin
          if( input_count == 0 )
            next_state = DONE_S;
          else
            next_state = FEED_S;
        end else if( o_store_word || ( o_pop_result && ( result_count == 1 ) ) ) begin
          next_state = READY_S;
        end
      end

      FEED_S: begin
        if( feed_count + 1'b1 == input_count )
          next_state = WAIT_S;
      end

      WAIT_S: begin
        if( o_push_result && ( result_count + 1'b1 == input_count ) )
          next_state = DONE_S;
      end

      default: begin
        next_state = READY_S;
      end
    endcase
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      input_count <= '0;
    else if( i_srst || ( o_pop_result && ( result_count == 1 ) ) )
      input_count <= '0;
    else if( o_store_word )
      input_count <= input_count + 1'b1;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      feed_count <= '0;
    else if( i_srst || start_batch )
      feed_count <= '0;
    else if( o_fetch_word )
      feed_count <= feed_count + 1'b1;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      result_count <= '0;
    else if( i_srst )
      result_count <= '0;
    else if( o_push_result )
      result_count <= result_count + 1'b1;
    else if( o_pop_result )
      result_count <= result_count - 1'b1;
  end

  assign o_wr_addr = input_count[ADDR_WIDTH-1:0];
  assign o_rd_addr = feed_count[ADDR_WIDTH-1:0];

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      o_iterations <= MAX_ITERATIONS;
    else if( i_srst )
      o_iterations <= MAX_ITERATIONS;
    else if( start_batch )
      o_iterations <= i_iterations;
  end

endmodule

