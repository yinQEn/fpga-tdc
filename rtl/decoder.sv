`timescale 1ns/1ps
// One rising edge on tap 0 selects one 384-bit word. The popcount
// travels through seven register banks with a matching validity pipeline.
module decoder(input wire clk, rst, input wire [383:0] taps,
               output wire event_valid, output reg [8:0] phase);
    reg [2:0] l1 [0:63];
    reg [3:0] l2 [0:31];
    reg [4:0] l3 [0:15];
    reg [5:0] l4 [0:7];
    reg [6:0] l5 [0:3];
    reg [7:0] l6 [0:1];
    reg [6:0] valid_pipe;
    reg previous;
    assign event_valid = valid_pipe[6];
    function automatic [2:0] ones6(input [5:0] x);
        ones6 = {2'b0,x[0]} + x[1] + x[2] + x[3] + x[4] + x[5];
    endfunction
    always @(posedge clk) begin
        if (rst) begin
            previous <= taps[0];
            valid_pipe <= '0;
        end else begin
            previous <= taps[0];
            valid_pipe <= {valid_pipe[5:0], taps[0] && !previous};
        end
        for (int i=0;i<64;i++) l1[i] <= ones6(taps[6*i+:6]);
        for (int i=0;i<32;i++) l2[i] <= l1[2*i] + l1[2*i+1];
        for (int i=0;i<16;i++) l3[i] <= l2[2*i] + l2[2*i+1];
        for (int i=0;i<8;i++)  l4[i] <= l3[2*i] + l3[2*i+1];
        for (int i=0;i<4;i++)  l5[i] <= l4[2*i] + l4[2*i+1];
        for (int i=0;i<2;i++)  l6[i] <= l5[2*i] + l5[2*i+1];
        phase <= l6[0] + l6[1];
    end
endmodule
