clear -all
analyze -sv12 src/baud_rate_gen.v
elaborate -top baud_rate_gen
clock clk
reset ~rst_n
prove -all
report
