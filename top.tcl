clear -all
analyze -sv12 \
  src/baud_rate_gen.v \
  src/transmitter.v \
  src/receiver.v \
  src/tt_um_blonghi_uart.v
elaborate -top tt_um_blonghi_uart
clock clk
reset ~rst_n
# The transmitter's tx_enb assumptions (one tick every 64 clocks) were for
# testing it alone. At the top, tx_enb comes from the real baud generator,
# so turn them off here.
assume -disable {*u_transmitter.as_tx_enb*}
assume -disable {*u_transmitter.as_tx_gap}
prove -all
report
