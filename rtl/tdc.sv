`timescale 1ns/1ps
// Standalone START/STOP TDC. The externally supplied sampling clock is
// 200 MHz. Raw counts are the primary result. No calibration is applied.
module tdc (
    input  wire clk, reset,
    input  wire start_signal, stop_signal,
    output wire result_valid, timeout,
    output wire [7:0] coarse_count,
    output wire [8:0] start_code, stop_code,
    output wire signed [21:0] nominal_ps
);
    wire [383:0] taps_a, taps_b;
    wire a_valid, b_valid;
    wire [8:0] a_phase, b_phase;

    (* KEEP_HIERARCHY = "yes" *)
    delay_line delay_line_start(.clk(clk), .hit(start_signal), .taps(taps_a));
    (* KEEP_HIERARCHY = "yes" *)
    delay_line delay_line_stop(.clk(clk), .hit(stop_signal), .taps(taps_b));

    // The two tap banks run continuously. Flush their pre-reset words
    // without fanning an asynchronous control into the carry columns.
    reg [1:0] flush;
    always @(posedge clk)
        flush <= reset ? 2'b11 : {flush[0],1'b0};
    wire clear_decode = reset || flush[1];
    decoder decode_start(.clk(clk), .rst(clear_decode), .taps(taps_a),
                         .event_valid(a_valid), .phase(a_phase));
    decoder decode_stop (.clk(clk), .rst(clear_decode), .taps(taps_b),
                         .event_valid(b_valid), .phase(b_phase));

    interval_meter measure (
        .clk(clk), .rst(reset),
        .start_valid(a_valid), .stop_valid(b_valid),
        .start_phase(a_phase), .stop_phase(b_phase),
        .coarse_count(coarse_count), .start_code(start_code), .stop_code(stop_code),
        .result_valid(result_valid), .timeout(timeout), .nominal_ps(nominal_ps)
    );
endmodule
