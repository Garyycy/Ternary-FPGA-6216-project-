module top_module_test(
    input clk_p_0, // sysclk0
    input clk_n_0,
    input sys_clk_p, // pcierefclk
    input sys_clk_n,
    input [3:0] pci_rxn,
    input [3:0] pci_rxp,
    output [3:0] pci_txn,
    output [3:0] pci_txp,
    input rst,
    input in_valid,
    output reg out_valid
);
// input xdma
wire [31:0] input_bram_addr=32'b0;
wire [255:0] input_activation;
wire sys_clk_gt;
wire sys_clk;

IBUFDS_GTE4 # (.REFCLK_HROW_CK_SEL(2'b00)) refclk_ibuf (.O(sys_clk_gt), .ODIV2(sys_clk), .I(sys_clk_p), .CEB(1'b0), .IB(sys_clk_n));

wire clk;
wire clk_hbm_fifo;
wire clk_hbm;
wire clk_xdma;
clk_wiz_sys clk_wiz_sys_inst
   (
    // Clock out ports
    .clk_out1(clk_hbm),     // output clk_out1, 100Mhz
    .clk_out2(clk),     // output clk_out2, 150Mhz
    .clk_out3(clk_hbm_fifo),     // output clk_out3, 450MHz
   // Clock in ports
    .clk_in1_p(clk_p_0),    // input clk_in1_p
    .clk_in1_n(clk_n_0)    // input clk_in1_n
);

// external input
xdma_bram u_xdma_bram (
    .BRAM_PORTB_0_addr (input_bram_addr),    
    .BRAM_PORTB_0_clk  (clk),     
    .BRAM_PORTB_0_din  (256'h0),      
    .BRAM_PORTB_0_dout (input_activation),            
    .BRAM_PORTB_0_en   (1'b1),        
    .BRAM_PORTB_0_rst  (rst),  
    .BRAM_PORTB_0_we   (32'h0),       // read only
    .pci_express_x4_rxn(pci_rxn),     
    .pci_express_x4_rxp(pci_rxp),
    .pci_express_x4_txn(pci_txn),
    .pci_express_x4_txp(pci_txp),
    .pcie_perstn       (~rst),   
    .sys_clk_gt_0 (sys_clk_gt),
    .sys_clk_0 (sys_clk)
  );

endmodule
