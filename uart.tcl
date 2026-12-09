clear -all
analyze -sv12 \
  src/baud_rate_gen.v \
  src/transmitter.v \
  src/receiver.v \
  src/tt_um_blonghi_uart.v
elaborate -top tt_um_blonghi_uart
clock clk
reset ~rst_n
get_design_info
prove -all
