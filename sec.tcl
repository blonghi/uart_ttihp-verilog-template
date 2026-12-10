clear -all
analyze -sv12 \
  src/baud_rate_gen.v \
  src/transmitter.v \
  src/receiver.v \
  src/uart_sec_top.v
elaborate -top uart_sec_top
clock clk
reset ~rst_n
# Same as top.tcl: tx_enb comes from the real baud generator here
assume -disable {*as_tx_enb*}
assume -disable {*as_tx_gap}
prove -all -time_limit 15m
report -file results/sec_report.txt
