`default_nettype none

module baud_rate_gen (
    input wire clk,
    input wire rst_n,
    input wire rx_sync,
    input wire tx_sync,
    output wire tx_enb,
    output wire rx_enb
);

// Timing assumptions:
//      Clock: 49.152 MHz
//      Baud: 9600 bits/second 
//      TX: 5120 cycles/bit (49.152 MHz / 9600)
//      RX: 320 cycles/RX tick (5120 / 16 = 320)

  reg [12:0] tx_counter;
  reg [12:0] rx_counter;


// 16x oversampling, we sample rx at 8th sample to account for timing asymmetry

  always @(posedge clk) begin
    if (!rst_n || rx_sync) rx_counter <= 0;
    else if (rx_counter == 319) rx_counter <= 0;
    else rx_counter <= rx_counter + 1'b1;
  end

  always @(posedge clk) begin
    if (!rst_n || tx_sync) tx_counter <= 0;
    else if (tx_counter == 5119) tx_counter <= 0;
    else tx_counter <= tx_counter + 1'b1;
  end

  assign tx_enb = (tx_counter == 5119) ? 1'b1 : 1'b0;
  assign rx_enb = (rx_counter == 159) ? 1'b1 : 1'b0;

  //covers
  c_tx_fires:
   cover property (@(posedge clk) (tx_enb == 1));

  c_rx_fires:
    cover property (@(posedge clk) (rx_enb == 1));

  //check counter does not go out of bounds
  a_rx_upper_bound:
    assert property (@(posedge clk) (rx_counter < 320));

//  a_tx_upper_bound:
//    assert property (@(posedge clk) (tx_counter < 5120));

  // does rx_enb fire exactly 159 cycles after rx_sync
  a_rx_enb_on_time:
    assert property (@(posedge clk) (rx_sync ##1 (!rx_sync && !rx_enb)[*159] |=>  rx_enb));

// does tx_enb fire exactly 5120 cycles after tx_sync
//  a_tx_on_time:
//    assert property (@(posedge clk) (tx_sync ##1 (!tx_sync && !tx_enb)[*5119] |=> tx_enb));

  // does tx_sync reset the counter
  a_tx_count_reset:
    assert property (@(posedge clk) disable iff (!rst_n) tx_sync |=> tx_counter == 0);

  //does tx_counter increment?
  a_tx_counts_up:
    assert property (@(posedge clk) (rst_n && !tx_sync && tx_counter != 5119) |=> tx_counter == $past(tx_counter) + 1);

  // without a new sync does rx and tx still repeat every 159 and 5119 cycles?
  a_rx_continues:
    assert property (@(posedge clk) disable iff (!rst_n) ((rx_enb && !rx_sync) ##1 (!rx_sync)[*319] |=> rx_enb ));


endmodule
