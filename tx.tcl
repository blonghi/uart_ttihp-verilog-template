clear -all
analyze -sv12 src/transmitter.v
elaborate -top transmitter
clock clk
reset ~rst_n
prove -all
report
