`timescale 1ns / 1ps

module cordic_batch #(
  parameter int MEM_DEPTH = 24
)(
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_srst,

  input  logic        i_start,
  input  logic [4:0]  i_iterations,
  output logic [2:0]  o_status,

  input  logic        i_write_word,
  input  logic [16:0] i_input_word,
  input  logic        i_read_word,
  output logic [15:0] o_output_word,

  output logic        o_invalid_state,
  output logic        o_bad_iterations,
  output logic        o_input_full
);

  localparam int ADDR_WIDTH = ( MEM_DEPTH > 1 ) ? $clog2(MEM_DEPTH) : 1;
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

  logic [16:0]            input_mem [0:MEM_DEPTH-1];
  logic [16:0]            ram_word;
  logic [COUNT_WIDTH-1:0] input_count;
  logic [COUNT_WIDTH-1:0] feed_count;
  logic [COUNT_WIDTH-1:0] result_count;
  logic [4:0]             iterations;

  logic        datapath_rst;
  logic        can_load;
  logic        start_batch;
  logic        store_word;
  logic        fetch_word;
  logic        pipe_valid_in;
  logic        pipe_valid_out;
  logic [15:0] pipe_result;

  logic        fifo_full;
  logic        fifo_empty;
  logic        push_result;
  logic        pop_result;
  logic [15:0] fifo_word;

  assign can_load         = ( state == READY_S ) ||
                            ( ( state == DONE_S ) && ( result_count == 0 ) );
  assign o_bad_iterations = i_start && can_load &&
                            ( ( i_iterations < MIN_ITERATIONS ) ||
                              ( i_iterations > MAX_ITERATIONS ) );
  assign o_input_full     = i_write_word && can_load && ( input_count == MEM_DEPTH );
  assign o_invalid_state  = ( ( i_start || i_write_word ) && ( !can_load ) ) ||
                            ( i_read_word && ( ( state != DONE_S ) || fifo_empty ) );

  assign start_batch = i_start && can_load && ( !o_bad_iterations );
  assign store_word  = i_write_word && can_load && ( !o_input_full );
  assign fetch_word  = ( state == FEED_S );
  assign push_result = pipe_valid_out && ( !fifo_full );
  assign pop_result  = i_read_word && ( state == DONE_S ) && ( !fifo_empty );

  assign o_status = ( state == READY_S ) ? ( STATUS_READY ) :
                    ( state == DONE_S )  ? ( STATUS_DONE )  : ( STATUS_BUSY );

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      datapath_rst <= 1'b1;
    else
      datapath_rst <= i_srst;
  end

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
        end else if( store_word || ( pop_result && ( result_count == 1 ) ) ) begin
          next_state = READY_S;
        end
      end

      FEED_S: begin
        if( feed_count + 1'b1 == input_count )
          next_state = WAIT_S;
      end

      WAIT_S: begin
        if( push_result && ( result_count + 1'b1 == input_count ) )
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
    else if( i_srst || ( pop_result && ( result_count == 1 ) ) )
      input_count <= '0;
    else if( store_word )
      input_count <= input_count + 1'b1;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      feed_count <= '0;
    else if( i_srst || start_batch )
      feed_count <= '0;
    else if( fetch_word )
      feed_count <= feed_count + 1'b1;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      result_count <= '0;
    else if( i_srst )
      result_count <= '0;
    else if( push_result )
      result_count <= result_count + 1'b1;
    else if( pop_result )
      result_count <= result_count - 1'b1;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst ) begin
      iterations    <= MAX_ITERATIONS;
      pipe_valid_in <= 1'b0;
      o_output_word <= '0;
    end else if( i_srst ) begin
      iterations    <= MAX_ITERATIONS;
      pipe_valid_in <= 1'b0;
      o_output_word <= '0;
    end else begin
      if( start_batch )
        iterations <= i_iterations;

      pipe_valid_in <= fetch_word;

      if( pop_result )
        o_output_word <= fifo_word;
    end
  end

  // RAM is written before Start and read only while feeding the pipeline.
  always_ff @( posedge i_clk ) begin
    if( store_word && ( !i_rst ) && ( !i_srst ) )
      input_mem[input_count[ADDR_WIDTH-1:0]] <= i_input_word;

    if( fetch_word )
      ram_word <= input_mem[feed_count[ADDR_WIDTH-1:0]];
  end

  cordic_pipeline #(
    .MAX_ITERATIONS ( MAX_ITERATIONS )
  ) cordic_inst (
    .i_clk      ( i_clk            ),
    .i_rst      ( datapath_rst      ),

    .i_valid    ( pipe_valid_in    ),
    .i_sel      ( ram_word[16]     ),
    .i_angle    ( ram_word[15:0]   ),
    .i_iter_sel ( iterations       ),

    .o_valid    ( pipe_valid_out   ),
    .o_result   ( pipe_result      )
  );

  cordic_fifo #(
    .DATA_WIDTH ( 16         ),
    .ADDR_WIDTH ( ADDR_WIDTH )
  ) fifo_inst (
    .i_clk   ( i_clk        ),
    .i_rst   ( datapath_rst  ),

    .i_wr_en ( push_result  ),
    .i_data  ( pipe_result  ),
    .o_full  ( fifo_full    ),

    .i_rd_en ( pop_result   ),
    .o_data  ( fifo_word    ),
    .o_empty ( fifo_empty   )
  );

endmodule
