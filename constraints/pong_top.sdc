# 50 MHz board reference clock
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# Derive the 148.4375 MHz PLL clock and its internal VCO clock.
derive_pll_clocks
derive_clock_uncertainty

# KEY/SW are asynchronous human-control inputs. They are not a
# synchronous external timing interface and must not create false
# pixel-clock setup requirements.
set_false_path -from [get_ports {KEY[*] SW[*]}]


# The derived PLL clock drives VGA_CLK and is the source-synchronous
# reference for all VGA data/control outputs.
set VGA_PIXEL_CLOCK [get_clocks {pll_inst|pll_inst|altera_pll_i|general[0].gpll~PLL_OUTPUT_COUNTER|divclk}]

# VGA_CLK is itself the clock output, not a data output; VGA_SYNC is tied low.
set_false_path -to [get_ports {VGA_CLK VGA_SYNC}]

# Constrain all synchronous VGA data/control outputs relative to the
# generated 148.4375 MHz pixel clock. Zero board delay is the conservative
# FPGA-internal baseline when monitor/PCB trace timing is not supplied.
set_output_delay -clock $VGA_PIXEL_CLOCK -max 0.000 \
    [get_ports {VGA_R[*] VGA_G[*] VGA_B[*] VGA_HS VGA_VS VGA_BLANK}]
set_output_delay -clock $VGA_PIXEL_CLOCK -min 0.000 \
    [get_ports {VGA_R[*] VGA_G[*] VGA_B[*] VGA_HS VGA_VS VGA_BLANK}]