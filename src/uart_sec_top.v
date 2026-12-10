`default_nettype none

// Sequential equivalence check: two copies of every submodule,
// wired the same way as tt_um_blonghi_uart, with the same inputs.
// The two copies must produce the same outputs on every clock.
module uart_sec_top (
    input wire       clk,
    input wire       rst_n,
    input wire       wr_enb,   // start sending a byte
    input wire [7:0] tx_data,  // byte to send
    input wire       rx        // serial input line
);

  //copy 1
  wire       tx_enb1, rx_enb1, tx_sync1, rx_sync1;
  wire       tx1, rx_valid1;
  wire [7:0] rx_data1;

  baud_rate_gen u_baud1 (
      .clk(clk), .rst_n(rst_n), .rx_sync(rx_sync1), .tx_sync(tx_sync1),
      .rx_enb(rx_enb1), .tx_enb(tx_enb1));

  transmitter u_tx1 (
      .clk(clk), .rst_n(rst_n), .wr_enb(wr_enb), .tx_enb(tx_enb1), .tx_data(tx_data),
      .tx(tx1), .tx_sync(tx_sync1));

  receiver u_rx1 (
      .clk(clk), .rst_n(rst_n), .rx_enb(rx_enb1), .rx(rx),
      .rx_sync(rx_sync1), .rx_data(rx_data1), .rx_valid(rx_valid1));

  //copy 2
  wire       tx_enb2, rx_enb2, tx_sync2, rx_sync2;
  wire       tx2, rx_valid2;
  wire [7:0] rx_data2;

  baud_rate_gen u_baud2 (
      .clk(clk), .rst_n(rst_n), .rx_sync(rx_sync2), .tx_sync(tx_sync2),
      .rx_enb(rx_enb2), .tx_enb(tx_enb2));

  transmitter u_tx2 (
      .clk(clk), .rst_n(rst_n), .wr_enb(wr_enb), .tx_enb(tx_enb2), .tx_data(tx_data),
      .tx(tx2), .tx_sync(tx_sync2));

  receiver u_rx2 (
      .clk(clk), .rst_n(rst_n), .rx_enb(rx_enb2), .rx(rx),
      .rx_sync(rx_sync2), .rx_data(rx_data2), .rx_valid(rx_valid2));

  //COVERS
  //tx line goes low (a frame starts)
  c_sec_tx_low:
    cover property (@(posedge clk) disable iff (!rst_n) !tx1);

  //receiver sees a start bit
  c_sec_rx_starts:
    cover property (@(posedge clk) disable iff (!rst_n) rx_sync1);

  //ASSERTS: outputs of the two copies match
  a_sec_tx:
    assert property (@(posedge clk) disable iff (!rst_n) tx1 == tx2);

  a_sec_rx_valid:
    assert property (@(posedge clk) disable iff (!rst_n) rx_valid1 == rx_valid2);

  a_sec_rx_data:
    assert property (@(posedge clk) disable iff (!rst_n) rx_data1 == rx_data2);

  //ASSERTS: signals between the submodules match
  a_sec_tx_enb:
    assert property (@(posedge clk) disable iff (!rst_n) tx_enb1 == tx_enb2);

  a_sec_rx_enb:
    assert property (@(posedge clk) disable iff (!rst_n) rx_enb1 == rx_enb2);

  a_sec_tx_sync:
    assert property (@(posedge clk) disable iff (!rst_n) tx_sync1 == tx_sync2);

  a_sec_rx_sync:
    assert property (@(posedge clk) disable iff (!rst_n) rx_sync1 == rx_sync2);

endmodule
