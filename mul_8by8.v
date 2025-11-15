module mul_8by8 (
    input wire clk,
    input wire rst,
    input wire start,
    input wire [7:0] a,  // 输入第一个8位整数
    input wire [7:0] b,  // 输入第二个8位整数
    output reg [15:0] product,  // 输出16位乘积
    output reg done
);

    // 部分乘积寄存器
    reg [15:0] partial_products [0:7];
    reg [15:0] sum_stage1 [0:3];
    reg [15:0] sum_stage2 [0:1];
    reg [15:0] sum_stage3;
    // ctrl signals
    reg valid_1;
    reg valid_2;
    reg valid_3;
    // 第一个流水线阶段：计算部分乘积
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            partial_products[0] <= 16'b0;
            partial_products[1] <= 16'b0;
            partial_products[2] <= 16'b0;
            partial_products[3] <= 16'b0;
            partial_products[4] <= 16'b0;
            partial_products[5] <= 16'b0;
            partial_products[6] <= 16'b0;
            partial_products[7] <= 16'b0;
            valid_1<=0;
        end else if (start) begin
            partial_products[0] <= b[0] ? {8'b0, a} : 16'b0;
            partial_products[1] <= b[1] ? {7'b0, a, 1'b0} : 16'b0;
            partial_products[2] <= b[2] ? {6'b0, a, 2'b0} : 16'b0;
            partial_products[3] <= b[3] ? {5'b0, a, 3'b0} : 16'b0;
            partial_products[4] <= b[4] ? {4'b0, a, 4'b0} : 16'b0;
            partial_products[5] <= b[5] ? {3'b0, a, 5'b0} : 16'b0;
            partial_products[6] <= b[6] ? {2'b0, a, 6'b0} : 16'b0;
            partial_products[7] <= b[7] ? {1'b0, a, 7'b0} : 16'b0;
            valid_1<=1;
        end else begin
            valid_1<=0;
        end
    end

    // 第二个流水线阶段：部分乘积求和（阶段1）
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sum_stage1[0] <= 16'b0;
            sum_stage1[1] <= 16'b0;
            sum_stage1[2] <= 16'b0;
            sum_stage1[3] <= 16'b0;
            valid_2<=0;
        end else if(valid_1) begin
            sum_stage1[0] <= partial_products[0] + partial_products[1];
            sum_stage1[1] <= partial_products[2] + partial_products[3];
            sum_stage1[2] <= partial_products[4] + partial_products[5];
            sum_stage1[3] <= partial_products[6] + partial_products[7];
            valid_2<=1;
        end else begin
            valid_2<=0;
        end
    end

    // 第三个流水线阶段：部分乘积求和（阶段2）
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sum_stage2[0] <= 16'b0;
            sum_stage2[1] <= 16'b0;
            valid_3<=0;
        end else if(valid_2) begin
            sum_stage2[0] <= sum_stage1[0] + sum_stage1[1];
            sum_stage2[1] <= sum_stage1[2] + sum_stage1[3];
            valid_3<=1;
        end else begin
            valid_3<=0;
        end

    end

    // 第四个流水线阶段：最终求和
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            product <= 16'b0;
            done <=0;
        end else if (valid_3) begin
            product <= sum_stage2[0] + sum_stage2[1];
            done <=1;
        end else begin
            done<=0;
        end
    end


endmodule
