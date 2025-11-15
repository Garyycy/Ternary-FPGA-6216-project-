set_property PACKAGE_PIN K28 [get_ports in_valid]
set_property PACKAGE_PIN J29 [get_ports out_valid]
set_property PACKAGE_PIN K29 [get_ports rst]
create_clock -name clk_p_0 -period 10.000 [get_ports clk_p_0]
set_property PACKAGE_PIN BJ43 [get_ports clk_p_0]
set_property PACKAGE_PIN BJ44 [get_ports clk_n_0]


create_clock -name sys_clk -period 10.000 [get_ports sys_clk_p]
set_property PACKAGE_PIN AL15 [get_ports sys_clk_p]
set_property PACKAGE_PIN AL14 [get_ports sys_clk_n]
# set_property LOC [get_package_pins -of_objects [get_bels [get_sites -filter {NAME =~ *COMMON*} -of_objects [get_iobanks -of_objects [get_sites GTYE4_CHANNEL_X1Y15]]]/REFCLK0P]] [get_ports pcie_refclk_clk_p]
# set_property LOC [get_package_pins -of_objects [get_bels [get_sites -filter {NAME =~ *COMMON*} -of_objects [get_iobanks -of_objects [get_sites GTYE4_CHANNEL_X1Y15]]]/REFCLK0N]] [get_ports pcie_refclk_clk_n]


# RX lanes
set_property PACKAGE_PIN AN1  [get_ports {pci_rxn[3]}]  ;# Bank 227 - MGTYRXN0_227
set_property PACKAGE_PIN AN2  [get_ports {pci_rxp[3]}]  ;# Bank 227 - MGTYRXP0_227

set_property PACKAGE_PIN AN5  [get_ports {pci_rxn[2]}]  ;# Bank 227 - MGTYRXN1_227
set_property PACKAGE_PIN AN6  [get_ports {pci_rxp[2]}]  ;# Bank 227 - MGTYRXP1_227

set_property PACKAGE_PIN AM3  [get_ports {pci_rxn[1]}]  ;# Bank 227 - MGTYRXN2_227
set_property PACKAGE_PIN AM4  [get_ports {pci_rxp[1]}]  ;# Bank 227 - MGTYRXP2_227

set_property PACKAGE_PIN AL1  [get_ports {pci_rxn[0]}]  ;# Bank 227 - MGTYRXN3_227
set_property PACKAGE_PIN AL2  [get_ports {pci_rxp[0]}]  ;# Bank 227 - MGTYRXP3_227

# TX lanes
set_property PACKAGE_PIN AP8  [get_ports {pci_txn[3]}]  ;# Bank 227 - MGTYTXN0_227
set_property PACKAGE_PIN AP9  [get_ports {pci_txp[3]}]  ;# Bank 227 - MGTYTXP0_227

set_property PACKAGE_PIN AN10 [get_ports {pci_txn[2]}]  ;# Bank 227 - MGTYTXN1_227
set_property PACKAGE_PIN AN11 [get_ports {pci_txp[2]}]  ;# Bank 227 - MGTYTXP1_227

set_property PACKAGE_PIN AM8  [get_ports {pci_txn[1]}]  ;# Bank 227 - MGTYTXN2_227
set_property PACKAGE_PIN AM9  [get_ports {pci_txp[1]}]  ;# Bank 227 - MGTYTXP2_227

set_property PACKAGE_PIN AL10 [get_ports {pci_txn[0]}]  ;# Bank 227 - MGTYTXN3_227
set_property PACKAGE_PIN AL11 [get_ports {pci_txp[0]}]  ;# Bank 227 - MGTYTXP3_227

create_waiver -type DRC -id {REQP-1839} -tags "1166691" -scope -internal -user "xdma" -desc "DRC expects synchronous pins to be provided to BRAM inputs. Since synchronization is present one stage before, it is safe to ignore" -objects [list [get_cells -hierarchical -filter {NAME =~ {*/blk_mem_xdma_inst/U0/inst_blk_mem_gen/*.ram}}] [get_cells -hierarchical -filter {NAME =~ {*/AXI_BRAM_CTL/U0/gint_inst*.mem_reg*} && PRIMITIVE_TYPE =~ {*BRAM*}}] [get_cells -hierarchical -filter {NAME =~ {*xdma_inst/U0/gint_inst*.mem_reg*} && PRIMITIVE_TYPE =~ {*BRAM*}}] [get_cells -hierarchical -filter {NAME =~ {*axi_bram_gen_bypass_inst/U0/gint_inst*.mem_reg*} && PRIMITIVE_TYPE =~ {*BRAM*}}] [get_cells -hierarchical -filter {NAME =~ {*/blk_mem_axiLM_inst/U0/inst_blk_mem_gen/*.ram}}] [get_cells -hierarchical -filter {NAME =~ {*/blk_mem_gen_bypass_inst/U0/inst_blk_mem_gen/*.ram}}]]

create_waiver -type CDC -id {CDC-1} -tags "1165825" -scope -internal -user "xdma" -desc "PCIe reset path -Safe to waive" -from [get_ports sys_rst_n] -to [get_pins -hier -filter {NAME =~ {*/user_clk_heartbeat_reg[*]/R}}]


