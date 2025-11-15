module top_module (
    input wire sys_clk_p,
    input wire sys_clk_n,
    input wire sys_rst,
    input wire start_read_write,
    input wire [28:0] read_address,
    input wire [28:0] write_address,
    output reg read_done,
    output reg write_done
);

wire c0_ddr4_ui_clk;
wire c0_ddr4_ui_clk_sync_rst;
wire c0_init_calib_complete;

reg c0_ddr4_app_en;
reg [28:0] c0_ddr4_app_addr;
reg [2:0] c0_ddr4_app_cmd;
reg c0_ddr4_app_wdf_end;
reg c0_ddr4_app_wdf_wren;
reg [511:0] c0_ddr4_app_wdf_data;
reg [63:0] c0_ddr4_app_wdf_mask;
wire c0_ddr4_app_rd_data_valid;
wire c0_ddr4_app_rdy;
wire c0_ddr4_app_wdf_rdy;
wire [511:0] c0_ddr4_app_rd_data;

// DDR4实例化
ddr4_0 ddr4_inst (
    .c0_init_calib_complete(c0_init_calib_complete),
    .c0_sys_clk_p(sys_clk_p),
    .c0_sys_clk_n(sys_clk_n),
    .c0_ddr4_ui_clk(c0_ddr4_ui_clk),
    .c0_ddr4_ui_clk_sync_rst(c0_ddr4_ui_clk_sync_rst),
    .c0_ddr4_app_en(c0_ddr4_app_en),
    .c0_ddr4_app_wdf_end(c0_ddr4_app_wdf_end),
    .c0_ddr4_app_wdf_wren(c0_ddr4_app_wdf_wren),
    .c0_ddr4_app_rd_data_valid(c0_ddr4_app_rd_data_valid),
    .c0_ddr4_app_rdy(c0_ddr4_app_rdy),
    .c0_ddr4_app_wdf_rdy(c0_ddr4_app_wdf_rdy),
    .c0_ddr4_app_addr(c0_ddr4_app_addr),
    .c0_ddr4_app_cmd(c0_ddr4_app_cmd),
    .c0_ddr4_app_wdf_data(c0_ddr4_app_wdf_data),
    .c0_ddr4_app_wdf_mask(c0_ddr4_app_wdf_mask),
    .c0_ddr4_app_rd_data(c0_ddr4_app_rd_data),
    .sys_rst(sys_rst)
);

// 状态机逻辑
reg [1:0] state, next_state;
parameter IDLE = 2'b00,
          READ = 2'b01,
          WRITE = 2'b10,
          DONE = 2'b11;

reg [8191:0] data_reg;
reg [6:0] counter;  // 8192位 / 64位 = 128次操作

// 状态机
always @(posedge c0_ddr4_ui_clk or posedge c0_ddr4_ui_clk_sync_rst) begin
    if (c0_ddr4_ui_clk_sync_rst) begin
        state <= IDLE;
    end else begin
        state <= next_state;
    end
end

always @(*) begin
    case (state)
        IDLE: begin
            if (start_read_write && c0_init_calib_complete) begin
                next_state = READ;
            end else begin
                next_state = IDLE;
            end
        end
        READ: begin
            if (counter == 7'd127 && c0_ddr4_app_rd_data_valid) begin
                next_state = WRITE;
            end else begin
                next_state = READ;
            end
        end
        WRITE: begin
            if (counter == 7'd127 && c0_ddr4_app_wdf_rdy) begin
                next_state = DONE;
            end else begin
                next_state = WRITE;
            end
        end
        DONE: begin
            next_state = IDLE;
        end
        default: next_state = IDLE;
    endcase
end

// 读写操作
always @(posedge c0_ddr4_ui_clk or posedge c0_ddr4_ui_clk_sync_rst) begin
    if (c0_ddr4_ui_clk_sync_rst) begin
        data_reg <= 8192'd0;
        counter <= 7'd0;
        read_done <= 1'b0;
        write_done <= 1'b0;
        c0_ddr4_app_en <= 1'b0;
        c0_ddr4_app_wdf_end <= 1'b0;
        c0_ddr4_app_wdf_wren <= 1'b0;
    end else begin
        case (state)
            IDLE: begin
                read_done <= 1'b0;
                write_done <= 1'b0;
                counter <= 7'd0;
                c0_ddr4_app_en <= 1'b0;
                c0_ddr4_app_wdf_end <= 1'b0;
                c0_ddr4_app_wdf_wren <= 1'b0;
            end
            READ: begin
                if (c0_ddr4_app_rdy) begin
                    c0_ddr4_app_addr <= read_address + counter;
                    c0_ddr4_app_cmd <= 3'b001;  // READ命令
                    c0_ddr4_app_en <= 1'b1;
                end
                if (c0_ddr4_app_rd_data_valid) begin
                    data_reg <= {c0_ddr4_app_rd_data, data_reg[8191:512]};
                    counter <= counter + 1;
                    if (counter == 7'd127) begin
                        read_done <= 1'b1;
                        c0_ddr4_app_en <= 1'b0;
                    end
                end
            end
            WRITE: begin
                if (c0_ddr4_app_rdy && c0_ddr4_app_wdf_rdy) begin
                    c0_ddr4_app_addr <= write_address + counter;
                    c0_ddr4_app_cmd <= 3'b000;  // WRITE命令
                    c0_ddr4_app_en <= 1'b1;
                    c0_ddr4_app_wdf_data <= data_reg[511:0];
                    c0_ddr4_app_wdf_mask <= 64'b0;
                    c0_ddr4_app_wdf_wren <= 1'b1;
                    c0_ddr4_app_wdf_end <= 1'b1;
                    data_reg <= data_reg >> 512;
                    counter <= counter + 1;
                    if (counter == 7'd127) begin
                        write_done <= 1'b1;
                        c0_ddr4_app_en <= 1'b0;
                        c0_ddr4_app_wdf_wren <= 1'b0;
                        c0_ddr4_app_wdf_end <= 1'b0;
                    end
                end
            end
            DONE: begin
                read_done <= 1'b0;
                write_done <= 1'b0;
            end
        endcase
    end
end

endmodule
