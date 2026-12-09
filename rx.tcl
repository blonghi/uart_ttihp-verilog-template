clear -all
analyze -sv12 src/receiver.v
elaborate -top receiver
clock clk
reset ~rst_n
prove -all
report
