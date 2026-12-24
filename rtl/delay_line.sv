`timescale 1ns/1ps
// A physical delay sensor, not a simulation delay model.
// Only the D pins of the first sampling bank are measurement endpoints.
module delay_line(input wire clk, hit, output wire [383:0] taps);
    wire [383:0] carry, sampled;
    for (genvar i=0; i<96; i++) begin : chain
        if (i==0) begin : origin
            (* DONT_TOUCH = "TRUE" *)
            CARRY4 first_carry(.CI(1'b0),.CYINIT(hit),.S(4'hf),.DI(4'h0),.CO(carry[3:0]),.O());
        end else begin : next_cell
            (* DONT_TOUCH = "TRUE" *)
            CARRY4 link(.CI(carry[4*i-1]),.CYINIT(1'b0),.S(4'hf),.DI(4'h0),.CO(carry[4*i+:4]),.O());
        end
    end
    for (genvar i=0; i<384; i++) begin : bank
        (* DONT_TOUCH = "TRUE", ASYNC_REG = "TRUE" *)
        FDRE #(.INIT(1'b0)) capture_ff(.C(clk),.CE(1'b1),.R(1'b0),.D(carry[i]),.Q(sampled[i]));
        (* DONT_TOUCH = "TRUE", ASYNC_REG = "TRUE" *)
        FDRE #(.INIT(1'b0)) settle_ff(.C(clk),.CE(1'b1),.R(1'b0),.D(sampled[i]),.Q(taps[i]));
    end
endmodule
