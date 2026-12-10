/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_blonghi_uart (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // X IOs: Input path
    output wire [7:0] uio_out,  // X IOs: Output path
    output wire [7:0] uio_oe,   // X IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // X always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  wire tx_enb;
  wire [7:0] tx_data = ui_in;

  wire rx_enb;
  wire rx_sync;
  wire tx_sync;
  wire [7:0] rx_data;
  wire rx_valid;

  // list all unused inputs to prevent warnings
  wire _unused = &{uio_in[7:2], ena};

  // uio[1:0] = input (wr_enb, rx), uio[7:2] = output (rx_data)
  assign uio_oe = 8'b1111_1100;

  // rx_data split: uio can't carry all 8 bits since uio[1:0] are reserved
  // as inputs (wr_enb, rx) see README pin table for full pin map
  assign uio_out[7:2] = rx_data[7:2];
  assign uo_out[3:2] = rx_data[1:0];

  wire wr_enb = uio_in[0];

  baud_rate_gen u_baudrate_generator (
      //inputs
      .clk(clk),
      .rst_n(rst_n),
      .rx_sync(rx_sync),
      .tx_sync(tx_sync),

      //outputs
      .rx_enb(rx_enb),
      .tx_enb(tx_enb)
  );

  transmitter u_transmitter (
      //inputs 
      .clk(clk),
      .rst_n(rst_n),
      .wr_enb(wr_enb),
      .tx_enb(tx_enb),
      .tx_data(tx_data),

      //outputs
      .tx(uo_out[0]),
      .tx_sync(tx_sync)
  );

  receiver u_receiver (
      // inputs
      .clk(clk),
      .rst_n(rst_n),
      .rx_enb(rx_enb),
      .rx(uio_in[1]),

      //outputs
      .rx_sync (rx_sync),
      .rx_data (rx_data),
      .rx_valid(rx_valid)
  );

  assign uo_out[1] = rx_valid;

  //unused pins
  assign uo_out[7:4] = 4'b0;
  assign uio_out[1:0] = 2'b0;

  // ================= FORMAL (top level) =================
  // State encoding in the submodules: IDLE=0, START=1, DATA=2, STOP=3

  //COVERS
  //can the transmitter start a frame from the top?
  c_top_tx_starts:
    cover property (@(posedge clk) disable iff (!rst_n) u_transmitter.state == 0 ##1 u_transmitter.state == 1);

  //does the tx pin go low (start bit)?
  c_top_tx_low:
    cover property (@(posedge clk) disable iff (!rst_n) !uo_out[0]);

  //can the receiver start a frame from the top?
  c_top_rx_starts:
    cover property (@(posedge clk) disable iff (!rst_n) u_receiver.state == 0 ##1 u_receiver.state == 1);

  //can a full byte come out of the top?
  c_top_rx_valid:
    cover property (@(posedge clk) disable iff (!rst_n) uo_out[1]);

  //ASSERTS: white-box
  //baud counters stay in range
  a_top_tx_count_range:
    assert property (@(posedge clk) disable iff (!rst_n) u_baudrate_generator.tx_counter < 5120);

  a_top_rx_count_range:
    assert property (@(posedge clk) disable iff (!rst_n) u_baudrate_generator.rx_counter < 320);

  //tx_sync from the transmitter resets the tx baud counter
  a_top_tx_sync_resets:
    assert property (@(posedge clk) disable iff (!rst_n) tx_sync |=> u_baudrate_generator.tx_counter == 0);

  //rx_sync from the receiver resets the rx baud counter
  a_top_rx_sync_resets:
    assert property (@(posedge clk) disable iff (!rst_n) rx_sync |=> u_baudrate_generator.rx_counter == 0);

  //tx pin is high while the transmitter is idle
  a_top_idle_high:
    assert property (@(posedge clk) disable iff (!rst_n) u_transmitter.state == 0 |-> uo_out[0]);

  //byte being sent stays the same while busy
  a_top_byte_stable:
    assert property (@(posedge clk) disable iff (!rst_n) u_transmitter.state != 0 |=> $stable(u_transmitter.tx_reg));

  //ASSERTS: black-box (pins only)
  //uio[1:0] are inputs, uio[7:2] are outputs
  a_top_uio_oe:
    assert property (@(posedge clk) disable iff (!rst_n) uio_oe == 8'b1111_1100);

  //unused outputs stay 0
  a_top_unused_uo:
    assert property (@(posedge clk) disable iff (!rst_n) uo_out[7:4] == 4'b0000);

  a_top_unused_uio:
    assert property (@(posedge clk) disable iff (!rst_n) uio_out[1:0] == 2'b00);

  //the byte on the pins matches the receiver's output
  a_top_rx_data_pins:
    assert property (@(posedge clk) disable iff (!rst_n) {uio_out[7:2], uo_out[3:2]} == rx_data);

  //rx_valid on the pin is only high for 1 clock
  a_top_rx_valid_one_cycle:
    assert property (@(posedge clk) disable iff (!rst_n) uo_out[1] |=> !uo_out[1]);

endmodule
