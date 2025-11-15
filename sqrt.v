module sqrt(
    input wire clk,
    input wire rst,
    input wire enable,
    input wire [7:0] in,
    output reg [7:0] out,
    output reg done
);

reg [7:0] temp;
reg [7:0] result;
wire[15:0] prod;
integer i;
reg [1:0] state;
reg [1:0] flag;
localparam IDLE = 2'd0,
           INIT = 2'd1,
           CALC = 2'd2,
           DONE = 2'd3;
mult_gen_0 sqrt_square (
    .CLK(clk),  // input wire CLK
    .A(result),      // input wire [7 : 0] A
    .B(result),      // input wire [7 : 0] B
    .P(prod)      // output wire [15 : 0] P
);
always @(posedge clk or posedge rst) begin
    if (rst) begin
        out <= 8'd0;
        done <= 0;
        state <= IDLE;
    end else begin
        case (state)
            IDLE: begin
                if (enable) begin
                    temp <= in;
                    result <= 0;
                    i <= 7;
                    state <= INIT;
                    flag<=0;
                end
            end
            INIT: begin
                result <= 0;
                state <= CALC;
            end
            CALC: begin
                if (i >= 0) begin
                    if (prod > temp) begin
                        result <= result & ~(1 << (i+1));
                        flag<=1;
                    end else if(prod < temp)begin
                        flag<=2;
                        result <= result | (1 << i);
                    end
                    i <= i - 1;
                end else begin
                    state <= DONE;
                end
            end
            DONE: begin
                if (result < 1) begin
                    result <= 1;
                end
                out <= result;
                done <= 1;
                state <= IDLE;
            end
        endcase
    end
end

endmodule
