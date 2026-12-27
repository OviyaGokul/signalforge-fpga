// 8-tap symmetric fixed-point FIR, 4 multipliers, elastic ready/valid interface.
// Sample and output values are signed Q1.15. Coefficients are signed Q1.15.
module fir_stream #(
    parameter logic signed [15:0] C0 = 16'sd1024,
    parameter logic signed [15:0] C1 = 16'sd3072,
    parameter logic signed [15:0] C2 = 16'sd6144,
    parameter logic signed [15:0] C3 = 16'sd6144
)(
    input  logic clk,
    input  logic rst,
    input  logic in_valid,
    output logic in_ready,
    input  logic signed [15:0] in_sample,
    output logic out_valid,
    input  logic out_ready,
    output logic signed [15:0] out_sample
);
    logic signed [15:0] hist [0:6];
    logic signed [16:0] p0, p1, p2, p3;
    logic signed [32:0] m0, m1, m2, m3;
    logic signed [34:0] acc, scaled;
    logic signed [15:0] quantized;
    integer i;

    assign in_ready = !rst && (!out_valid || out_ready);
    always_comb begin
        p0 = $signed({in_sample[15],in_sample}) + $signed({hist[6][15],hist[6]});
        p1 = $signed({hist[0][15],hist[0]}) + $signed({hist[5][15],hist[5]});
        p2 = $signed({hist[1][15],hist[1]}) + $signed({hist[4][15],hist[4]});
        p3 = $signed({hist[2][15],hist[2]}) + $signed({hist[3][15],hist[3]});
        m0 = p0 * C0;
        m1 = p1 * C1;
        m2 = p2 * C2;
        m3 = p3 * C3;
        acc = $signed({{2{m0[32]}},m0}) + $signed({{2{m1[32]}},m1})
            + $signed({{2{m2[32]}},m2}) + $signed({{2{m3[32]}},m3});
        scaled = acc >>> 15;
        if (scaled > 35'sd32767) quantized = 16'sh7fff;
        else if (scaled < -35'sd32768) quantized = 16'sh8000;
        else quantized = scaled[15:0];
    end

    // One elastic output slot. The history shifts only on input transfer.
    // Output data and valid remain stable when the downstream is stalled.
    always_ff @(posedge clk) begin
        if (rst) begin
            out_valid <= 1'b0;
            out_sample <= '0;
            for (i=0;i<7;i=i+1) hist[i] <= '0;
        end else if (in_ready) begin
            out_valid <= in_valid;
            if (in_valid) begin
                out_sample <= quantized;
                for (i=6;i>0;i=i-1) hist[i] <= hist[i-1];
                hist[0] <= in_sample;
            end
        end
    end
endmodule

