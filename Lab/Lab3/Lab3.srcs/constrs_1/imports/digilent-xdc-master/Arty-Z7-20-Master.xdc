## Clock Signal (T?o ràng bu?c xung nh?p cho clock_proc)
set_property -dict { PACKAGE_PIN H16    IOSTANDARD LVCMOS33 } [get_ports { clock_proc }];
create_clock -add -name sys_clk_pin -period 8.00 -waveform {0 4} [get_ports { clock_proc }];

## Reset Button (Gán chân rst vào nút b?m BTN0)
set_property -dict { PACKAGE_PIN D19    IOSTANDARD LVCMOS33 } [get_ports { rst }];

## Halt LED (Gán chân halt vào ?èn LED0 ?? xem k?t qu?)
set_property -dict { PACKAGE_PIN R14    IOSTANDARD LVCMOS33 } [get_ports { halt }];
set_property -dict { PACKAGE_PIN M20   IOSTANDARD LVCMOS33 } [get_ports { clock_mem }];
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets clock_mem_IBUF]

