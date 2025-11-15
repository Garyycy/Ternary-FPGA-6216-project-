module tb_hbm_interface_0;

  // Testbench signals
  reg hbm_clk;
  reg clk;
  reg [32:0] raddr;
  reg read_en;
  wire [255:0] out_data_0, out_data_1, out_data_2, out_data_3, out_data_4;
  wire [255:0] out_data_5, out_data_6, out_data_7, out_data_8, out_data_9;
  wire [255:0] out_data_10, out_data_11, out_data_12, out_data_13, out_data_14;
  wire [255:0] out_data_15;
  wire [15:0] rvalid;

  // Instantiate the DUT
  hbm_interface_0 dut (
    .hbm_clk(hbm_clk),
    .clk(clk),
    .raddr(raddr),
    .read_en(read_en),
    .out_data_0(out_data_0),
    .out_data_1(out_data_1),
    .out_data_2(out_data_2),
    .out_data_3(out_data_3),
    .out_data_4(out_data_4),
    .out_data_5(out_data_5),
    .out_data_6(out_data_6),
    .out_data_7(out_data_7),
    .out_data_8(out_data_8),
    .out_data_9(out_data_9),
    .out_data_10(out_data_10),
    .out_data_11(out_data_11),
    .out_data_12(out_data_12),
    .out_data_13(out_data_13),
    .out_data_14(out_data_14),
    .out_data_15(out_data_15),
    .rvalid(rvalid)
  );

  // Clock generation
  always begin
    #1.11 hbm_clk = ~hbm_clk;  // 900 MHz clock
  end

  always begin
    #5 clk = ~clk;  // 50 MHz clock
  end

  // Testbench logic
  integer i;
  initial begin
    // Initialize signals
    hbm_clk = 0;
    clk = 0;
    raddr = 0;
    read_en = 0;

    // Wait for global reset
    #100;
    
    // Test: Increment address and check rvalid
    for (i = 0; i < 16; i = i + 1) begin
      // Increment address
      raddr = i;
      read_en = 1;
      #10; 
      read_en = 0;
      #10;
    end

  end

endmodule
