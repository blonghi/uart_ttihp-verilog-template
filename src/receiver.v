`default_nettype none

module receiver (
    input wire clk,
    input wire rst_n,

    input wire rx_enb,  // rx baud tick 
    input wire rx,

    output reg rx_sync,
    output reg [7:0] rx_data,
    output reg rx_valid
);


  typedef enum reg [1:0] {
    IDLE  = 2'b00,
    START = 2'b01,
    DATA  = 2'b10,
    STOP  = 2'b11
  } state_t;

  state_t state;

  reg rx_meta, rx_s;

  always @(posedge clk) begin
    if (!rst_n) begin
      rx_meta <= 1'b1;
      rx_s <= 1'b1;
    end else begin
      rx_meta <= rx;
      rx_s <= rx_meta;
    end
  end

  // Detects the start bit
  reg rx_prev;
  wire falling_edge = (rx_prev == 1'b1) && (rx_s == 1'b0);

  // Tracks the index of the bit being sampled
  reg [3:0] bit_index;

  // Counts the 16 sampling ticks to collect data at tick 8
  reg [3:0] rx_counter;

  // Stores the received byte until the stop bit is validated.
  reg [7:0] shift_reg;


  always @(posedge clk) begin
    if (!rst_n) begin
      state <= IDLE;
      rx_valid <= 0;
      rx_data <= 0;
      shift_reg <= 0;
      rx_sync <= 0;
      bit_index <= 0;
      rx_counter <= 0;
      rx_prev <= 1'b1;



    end else begin
      rx_prev <= rx_s;

      case (state)

        IDLE: begin
          shift_reg <= 0;
          rx_valid  <= 0;


          if (falling_edge) begin
            rx_sync <= 1;
            state   <= START;
          end
        end

        START: begin
          bit_index <= 0;
          rx_sync <= 0;
          rx_counter <= 0;


          if (rx_enb) state <= DATA;

        end

        DATA: begin

          if (rx_enb) begin
            if (bit_index < 9) begin
              rx_counter <= rx_counter + 1;


              if (rx_counter == 8 & bit_index > 0) begin
                shift_reg[bit_index-1] <= rx_s;
              end

              if (bit_index == 8 && rx_counter == 15) begin
                rx_valid <= 0;
                state <= STOP;
              end


              if (rx_counter == 15) begin
                rx_counter <= 0;
                bit_index  <= bit_index + 1;
              end
            end

          end
        end

        STOP: begin
          if (rx_enb) begin
            rx_counter <= rx_counter + 1;
            if (rx_counter == 8) begin
              if (rx_s) begin rx_data <= shift_reg; rx_valid <= 1; end
              state <= IDLE;
            end
          end
        end

      endcase
    end
  end

  //ASSUMPTIONS
  //rx enb is only high for 1 clock
  as_rx_enb_one_cycle:
    assume property (@(posedge clk) disable iff (!rst_n)
      rx_enb |=> !rx_enb);

  //COVERS
  //can we go from idle to start
  c_rx_frame_starts:
    cover property (@(posedge clk) disable iff (!rst_n)
      state == IDLE ##1 state == START);

  //can we receive a valid byte
  c_rx_frame_done:
    cover property (@(posedge clk) disable iff (!rst_n) rx_valid);

  //ASSERTS: white-box
  //a falling edge in idle starts the frame
  a_rx_starts:
    assert property (@(posedge clk) disable iff (!rst_n)
      state == IDLE && falling_edge |=> state == START && rx_sync);

  //a tick in start takes us to data
  a_start_data:
    assert property (@(posedge clk) disable iff (!rst_n)
      state== START && rx_enb |=> state == DATA);

  //the last tick of bit 7 takes us to stop
  a_data_stop:
    assert property (@(posedge clk) disable iff (!rst_n)
      state == DATA && rx_enb && bit_index == 8 && rx_counter == 15
      |=> state == STOP);

  //a high stop bit makes rx_valid go high
  a_good_stop:
    assert property (@(posedge clk) disable iff (!rst_n)
      state == STOP && rx_enb && rx_counter== 8 && rx_s |=> rx_valid);

  //a low stop bit leaves rx_valid low
  a_bad_stop:
    assert property (@(posedge clk) disable iff (!rst_n)
      state == STOP && rx_enb && rx_counter == 8 && !rx_s |=> !rx_valid);

  //ASSERTS: black-box
  //rx_sync is only high for 1 clock
  a_rx_sync_one_cycle:
    assert property (@(posedge clk) disable iff (!rst_n)
      rx_sync |=> !rx_sync);

  //rx_valid is only high for 1 clock
  a_rx_valid_one_cycle:
    assert property (@(posedge clk) disable iff (!rst_n)
      rx_valid |=> !rx_valid);
      
endmodule
