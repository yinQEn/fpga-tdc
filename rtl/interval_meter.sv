`timescale 1ns/1ps
// Pair events in decoder time. The two equal pipeline delays cancel.
// A pending START wins over new STARTs. The first STOP at age 0..255
// closes the pair. The arithmetic can accept a new pair every cycle.
module interval_meter (
    input wire clk, rst, start_valid, stop_valid,
    input wire [8:0] start_phase, stop_phase,
    output reg result_valid, timeout,
    output reg [7:0] coarse_count,
    output reg [8:0] start_code, stop_code,
    output reg signed [21:0] nominal_ps
);
    reg pending;
    reg [7:0] age;
    reg [8:0] first_code;
    wire paired = stop_valid && (pending || start_valid);
    wire expired = pending && age == 8'd255 && !stop_valid;

    always @(posedge clk) begin
        if (rst) begin
            pending <= 0;
            age <= 0;
        end else if (pending) begin
            if (stop_valid || expired) pending <= 0;
            else age <= age + 1'b1;
        end else if (start_valid && !stop_valid) begin
            first_code <= start_phase;
            pending <= 1;
            age <= 1;
        end
    end

    // Equal latency for paired events and timeout. Preserve raw codes
    // even when an uncalibrated estimate happens to be negative.
    reg [1:0] valid_pipe, timeout_pipe;
    reg [7:0] ticks, ticks_d;
    reg [8:0] a, b, a_d, b_d;
    reg [21:0] coarse_ps, a_ps, b_ps;
    wire [21:0] hi = {ticks,12'b0} + {ticks,10'b0};
    wire [21:0] lo = {ticks,7'b0} - {ticks,3'b0};

    always @(posedge clk) begin
        if (rst) begin
            valid_pipe <= 0;
            timeout_pipe <= 0;
            result_valid <= 0;
            timeout <= 0;
            coarse_count <= 0;
            start_code <= 0;
            stop_code <= 0;
            nominal_ps <= 0;
        end else begin
            valid_pipe <= {valid_pipe[0], paired};
            timeout_pipe <= {timeout_pipe[0], expired};
            result_valid <= valid_pipe[1];
            timeout <= timeout_pipe[1];

            ticks <= pending ? age : 0;
            a <= pending ? first_code : start_phase;
            b <= stop_phase;
            ticks_d <= ticks;
            a_d <= a;
            b_d <= b;
            // Nominal model only. 5000 = 4096 + 1024 - 128 + 8.
            coarse_ps <= hi - lo;
            a_ps <= {a,4'b0} + a;
            b_ps <= {b,4'b0} + b;
            if (valid_pipe[1]) begin
                coarse_count <= ticks_d;
                start_code <= a_d;
                stop_code <= b_d;
                nominal_ps <= $signed(coarse_ps) + $signed(a_ps) - $signed(b_ps);
            end
        end
    end
endmodule
