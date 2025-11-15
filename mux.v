module mux_4_1(
    input sel,
    input [7:0] a,
    input [7:0] b,
    output [7:0] out
);
genvar j;
generate
    for(j=0;j<7;j=j+1)begin: sel_input_0
        MUXF7 mux_inst_0 (
            .I0(a[j+1]),
            .I1(b[j+1]),
            .S(sel),
            .O(out[j+1])
        );
    end
endgenerate
assign out[0]=a[0];
endmodule
