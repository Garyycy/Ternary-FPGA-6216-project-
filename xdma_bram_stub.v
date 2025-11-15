module xdma_bram_stub (
    input  wire [31:0]  BRAM_PORTB_0_addr,
    input  wire         BRAM_PORTB_0_clk,
    input  wire [255:0] BRAM_PORTB_0_din,
    output reg  [255:0] BRAM_PORTB_0_dout,
    input  wire         BRAM_PORTB_0_en,
    input  wire         BRAM_PORTB_0_rst,
    input  wire [31:0]  BRAM_PORTB_0_we,
    input  wire         m_axi_aclk_0,
    input  wire         m_axi_aresetn_0,
    input  wire [3:0]   pci_express_x4_rxn,
    input  wire [3:0]   pci_express_x4_rxp,
    output wire [3:0]   pci_express_x4_txn,
    output wire [3:0]   pci_express_x4_txp,
    input  wire         pcie_perstn,
    input  wire         sys_clk_gt_0,
    input  wire         sys_clk_0
);

    // 屏蔽 PCIe 传输逻辑，仿真时始终输出全 1
    assign pci_express_x4_txn = 4'b0;
    assign pci_express_x4_txp = 4'b0;

    always @(posedge BRAM_PORTB_0_clk) begin
        if (BRAM_PORTB_0_rst) begin
            BRAM_PORTB_0_dout <= 256'b0;
        end else if (BRAM_PORTB_0_en) begin
            BRAM_PORTB_0_dout <= {256{1'b1}}; // 256 个 1
        end
    end

endmodule