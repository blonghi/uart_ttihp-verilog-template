`default_nettype none

module transmitter (
    input wire clk,
    input wire rst_n,

    input wire wr_enb,  // New byte is ready, start transmitting
    input wire tx_enb,  // Advance to the next bit
    input wire [7:0] tx_data,  // Byte to transmit

    output reg tx,
    output reg tx_sync
);

  // 1 start bit, 8 data bits, 1 stop bit

  // Tracks the index of the bit being transmitted.
  // 
  reg [2:0] bit_index;

  // Temporary storage of the byte currently being transmitted.
  reg [7:0] tx_reg;

  // Tracks the two ticks needed to complete stop-bit phase
  reg stop_phase;

  //Temporary storage for FV
  reg [7:0] tx_data_copy;

  reg just_entered_start;

  typedef enum reg [1:0] {
    IDLE  = 2'b00,
    START = 2'b01,
    DATA  = 2'b10,
    STOP  = 2'b11
  } state_t;

  state_t state;

  always @(posedge clk) begin
    if (!rst_n) begin
      state <= IDLE;
      tx <= 1;
      bit_index <= 0;
      tx_reg <= 0;
      stop_phase <= 0;
      tx_sync <= 0;
      just_entered_start <= 0;

    end else begin

      case (state)

        IDLE: begin
          tx <= 1;
          bit_index <= 0;
          stop_phase <= 0;
          tx_sync <= 0;
          just_entered_start <= 0;

          if (wr_enb) begin
            state  <= START;
            tx_reg <= tx_data;
            tx_sync <= 1;
            just_entered_start <= 1;

            //for FV:
            tx_data_copy <= tx_data;
          end
        end

        START: begin
          tx <= 0;
          tx_sync <= 0;

          if (just_entered_start) begin
            just_entered_start <= 0;
          end else if (tx_enb) begin
            tx <= tx_reg[0];
            bit_index <= 1;
            state <= DATA;
          end
        end

        DATA: begin
          if (tx_enb) begin
            tx <= tx_reg[bit_index];

            if (bit_index == 7) state <= STOP;
            else bit_index <= bit_index + 1;
          end
        end

        STOP: begin
          if (tx_enb) begin
            if (!stop_phase) begin
              tx <= 1;
              stop_phase <= 1;
            end else begin
              state <= IDLE;
              stop_phase <= 0;
            end
          end
        end

      endcase
    end
  end

  //ASSUMPTIONS
  as_wr_enb_1_cycle:
    assume property (@(posedge clk) wr_enb |=> !wr_enb);

  //assume tx enb comes once every 64 clocks
  as_tx_enb_restarts:
    assume property (@(posedge clk) disable iff (!rst_n) ((tx_enb && !tx_sync) ##1 (!tx_sync)[*63] |=> tx_enb));

  as_tx_enb_starts:
    assume property (@(posedge clk) (tx_sync ##1 (!tx_sync && !tx_enb)[*63] |=> tx_enb));

  as_tx_gap:
    assume property (@(posedge clk) disable iff (!rst_n) (tx_enb |=> (!tx_enb)[*63]));

  //no tx_enb for 63 clocks after sync
  as_tx_enb_quiet_after_sync:
    assume property (@(posedge clk) disable iff (!rst_n) tx_sync |=> (!tx_enb)[*63]);

  //tx_enb should eventually show up
  as_tx_enb_fair:
    assume property (@(posedge clk) disable iff (!rst_n) s_eventually tx_enb);

  //COVERS
  //idle goes to start in 1 clock
  c_tx_frame_starts:
    cover property (@(posedge clk) disable iff (!rst_n) state == IDLE ##1 state == START);

  //stop goes to idle in 1 clock
  c_tx_frame_done:
    cover property (@(posedge clk) disable iff (!rst_n) state == STOP ##1 state == IDLE);

  //can we start again right after going idle?
  c_tx_back_to_back:
    cover property (@(posedge clk) disable iff (!rst_n) state == STOP ##1 state == IDLE ##1 state == START);

  //get a write while we're still sending
  c_tx_busy_write:
    cover property (@(posedge clk) disable iff (!rst_n) state!= IDLE && wr_enb);

  //see a 1 on tx in data
  c_tx_data_one:
    cover property (@(posedge clk) disable iff (!rst_n) state == DATA && tx);

  //ASSERTS: white-box
  //tx is high waiting for wr_enb
  a_idle_high:
    assert property (@(posedge clk) disable iff (!rst_n) state == IDLE |-> tx);

  //tx pulls low when entering start
  a_tx_pulls_low:
    assert property (@(posedge clk) disable iff (!rst_n) (state == IDLE && wr_enb) |=> state == START |=> tx== 0);

  //when we get wr_enb, do we fire sync on the next clock cycle?
  a_tx_sync_fires:
    assert property (@(posedge clk) disable iff (!rst_n) (state == IDLE && wr_enb) |=> tx_sync == 1);

  //tx_reg should stay the same while we're sending
  a_byte_stable:
    assert property (@(posedge clk) disable iff (!rst_n) state != IDLE |=> $stable(tx_reg));

  //start eventually goes to data
  a_start_data:
    assert property (@(posedge clk) disable iff (!rst_n) state == START |=> s_eventually state == DATA);

  //data eventually goes to stop
  a_data_stop:
    assert property (@(posedge clk) disable iff (!rst_n) state == DATA |=> s_eventually state == STOP);

  //go back to idle after the second stop tick
  a_stop_idle:
    assert property (@(posedge clk) disable iff (!rst_n) (state == STOP && tx_enb) |=> ##63 (state == STOP && tx_enb && stop_phase) |=> state == IDLE);

  //ASSERTS: black-box
  //sync is only high for 1 clock
  a_tx_sync_one_cycle:
    assert property (@(posedge clk) disable iff (!rst_n) tx_sync |=> !tx_sync);

  //wr_enb while busy shouldn't fire sync again
  a_busy_write_ignored:
    assert property (@(posedge clk) disable iff (!rst_n) (state != IDLE && wr_enb) |=> !tx_sync);

  //tx stays low until the first tx_enb
  a_tx_start_bit_low:
    assert property (@(posedge clk) disable iff (!rst_n) (state == IDLE && wr_enb) ##2 (!tx_enb)[*1:$] |-> !tx);

  //check each data bit starting at bit 0
  genvar k;
  for (k= 1; k <= 8; k = k + 1) begin : g_data_bit
    a_tx_data_bit:
      assert property (@(posedge clk) disable iff (!rst_n) (state == IDLE && wr_enb) ##2 tx_enb[->k] |=> tx == tx_data_copy[k-1]);
  end

  //tx goes high after tick 9 for the stop bit
  a_tx_stop_bit:
    assert property (@(posedge clk) disable iff (!rst_n) (state == IDLE && wr_enb) ##2 tx_enb[->9] |=> tx);

endmodule