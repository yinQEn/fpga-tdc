`timescale 1ns/1ps
module tb_tdc;
    bit clk, reset=1, start_signal, stop_signal;
    wire result_valid, timeout;
    wire [7:0] coarse_count;
    wire [8:0] start_code, stop_code;
    wire signed [21:0] nominal_ps;
    always #2.5 clk = ~clk;
    tdc dut(.*);

    bit unit_rst=1;
    bit [383:0] word_in;
    wire word_valid;
    wire [8:0] count_out;
    decoder pop(.clk(clk),.rst(unit_rst),.taps(word_in),.event_valid(word_valid),.phase(count_out));

    bit start_valid, stop_valid;
    bit [8:0] start_phase, stop_phase;
    wire [7:0] ticks;
    wire [8:0] first, last;
    wire signed [21:0] estimate;
    wire good, bad;
    interval_meter meter(
        .clk(clk), .rst(unit_rst),
        .start_valid(start_valid), .stop_valid(stop_valid),
        .start_phase(start_phase), .stop_phase(stop_phase),
        .coarse_count(ticks), .start_code(first), .stop_code(last),
        .nominal_ps(estimate), .result_valid(good), .timeout(bad)
    );

    task automatic check_word(input bit [383:0] vector, input integer expected);
        word_in=vector;
        @(negedge clk);
        word_in=0;
        repeat (5) begin
            if (word_valid !== 0) $fatal(1,"early decoder event");
            @(negedge clk);
        end
        if (word_valid !== 0) $fatal(1,"decoder valid out of alignment");
        @(negedge clk);
        if (word_valid !== 1 || count_out !== expected)
            $fatal(1,"decoder got %d wanted %d",count_out,expected);
        @(negedge clk);
        if (word_valid !== 0) $fatal(1,"duplicate decoder event");
    endtask

    task automatic pair_test(input integer distance, a, b);
        integer expected;
        expected = 5000*distance + 17*(a-b);
        start_phase=a;
        stop_phase=b;
        start_valid=1;
        stop_valid=(distance==0);
        @(negedge clk);
        start_valid=0;
        if (distance>0) begin
            repeat(distance-1) @(negedge clk);
            stop_valid=1;
            @(negedge clk);
        end
        stop_valid=0;
        repeat(2) @(negedge clk);
        if ({bad,good}!==2'b01 || $signed(estimate)!==expected ||
            ticks!==distance || first!==a || last!==b)
            $fatal(1,"pair %0d %0d %0d expected %0d got %0d",distance,a,b,expected,estimate);
        @(negedge clk);
        if ({bad,good}!==2'b00) $fatal(1,"duplicate result");
    endtask

    task automatic unit_tests;
        bit [383:0] v;
        repeat (20) @(negedge clk);
        unit_rst=0;
        repeat (8) @(negedge clk);
        v=0;
        for (integer i=0;i<384;i++) begin
            v[i]=1;
            check_word(v,i+1);
        end
        v='1; v[17]=0; v[156]=0; v[290]=0;
        check_word(v,381);
        word_in='1;
        repeat(7) @(negedge clk);
        if ({word_valid,count_out}!=={1'b1,9'd384}) $fatal(1,"all ones");
        repeat(10) begin
            @(negedge clk);
            if (word_valid!==0) $fatal(1,"duplicate on held hit");
        end
        word_in=0;
        $display("PASS_DECODER 384 prefixes, three holes, held input");
        pair_test(0,384,1);
        pair_test(0,31,31);
        pair_test(0,2,3);
        pair_test(1,1,384);
        pair_test(4,30,120);
        pair_test(17,384,0);
        pair_test(255,311,90);
        // Sweep every legal coarse count against varying fine-code pairs.
        // The reference uses ordinary integer multiplication, independent
        // of the pipelined datapath in the implementation.
        for (integer k=0;k<256;k++)
            pair_test(k, (101*k+51)%385, (113*k+77)%385);
        // Pending START wins. Another START arriving with the STOP
        // also cannot overwrite the original phase.
        start_valid=1; start_phase=230;
        @(negedge clk); start_phase=20;
        @(negedge clk); start_phase=45; stop_valid=1; stop_phase=80;
        @(negedge clk); start_valid=0; stop_valid=0;
        repeat(2) @(negedge clk);
        if (!good || first!==230 || last!==80 || ticks!==2 || estimate!==12550)
            $fatal(1,"pending start replaced");
        // Consecutive same-sample pairs must remain in order.
        start_valid=1; stop_valid=1; start_phase=60; stop_phase=100;
        @(negedge clk); start_phase=384; stop_phase=1;
        @(negedge clk); start_valid=0; stop_valid=0;
        @(negedge clk);
        if (good!==1 || estimate!==-680) $fatal(1,"signed estimate");
        @(negedge clk);
        if (good!==1 || estimate!==6511) $fatal(1,"pair ordering");
        @(negedge clk);
        if (good!==0 || bad!==0) $fatal(1,"pipeline drain");
        $display("PASS_METER 263 isolated pairs, 256 coarse codes, repeated and consecutive starts");
    endtask

    integer results=0, timeouts=0;
    bit watching;
    always @(negedge clk) if (watching) begin
        if ($isunknown({timeout,result_valid}) || (timeout && result_valid))
            $fatal(1,"bad response flags");
        if (result_valid) results++;
        if (timeout) timeouts++;
    end

    task automatic pin_tests;
        integer gap;
        reset=0;
        repeat(4) @(negedge clk);
        watching=1;
        // Stray STOP and mid-pipeline reset.
        #0.5; stop_signal=1; #6; stop_signal=0;
        repeat(16) @(negedge clk);
        start_signal=1; stop_signal=1;
        repeat(2) @(negedge clk);
        start_signal=0; stop_signal=0; reset=1;
        @(negedge clk); reset=0;
        repeat(16) @(negedge clk);
        // Reset while waiting for a STOP. No timeout may leak through.
        start_signal=1;
        repeat(2) @(negedge clk); start_signal=0;
        repeat(16) @(negedge clk); reset=1;
        @(negedge clk); reset=0;
        repeat(280) @(negedge clk);
        if (results!=0 || timeouts!=0) $fatal(1,"stray event or reset leak");
        // A STOP at cycle 256 is too late. No result, exactly one timeout.
        #0.5; start_signal=1;
        repeat(2) @(negedge clk); start_signal=0;
        repeat(254) @(negedge clk); #0.5; stop_signal=1;
        repeat(2) @(negedge clk); stop_signal=0;
        repeat(18) @(negedge clk);
        if (results!=0 || timeouts!=1 || nominal_ps!==0) $fatal(1,"late stop");
        $display("PASS_RECOVERY stray stop, reset, timeout at 255 and late stop at 256");

        for (integer i=0; i<1000; i++) begin
            gap = (i==0) ? 3 : (i==1) ? 0 : (i==2) ? 255 : (i*17)%29;
            // Offset the two input edges from a clock edge. Both hit
            // within the same relative bin, 0.7 ns apart in phase.
            @(negedge clk); #0.5; start_signal=1;
            fork
                begin
                    if (i%23==0) #18;
                    else #6;
                    start_signal=0;
                end
                begin
                    #(gap*5+0.7); stop_signal=1;
                    #6; stop_signal=0;
                end
            join
            @(posedge result_valid); #0.05;
            if (coarse_count!==gap || start_code!==384 || stop_code!==384 ||
                $signed(nominal_ps)!==gap*5000 || timeout!==0)
                $fatal(1,"shot %0d gap %0d observed %d %d %d %d",
                       i,gap,coarse_count,start_code,stop_code,nominal_ps);
            @(negedge clk);
            @(negedge clk);
            if (result_valid!==0) $fatal(1,"extended result strobe");
        end
        repeat(20) @(negedge clk);
        if (results!=1000 || timeouts!=1) $fatal(1,"totals %0d %0d",results,timeouts);
        $display("PASS_CORE pairs=%0d timeouts=%0d",results,timeouts);
    endtask

    initial begin
        unit_tests();
        pin_tests();
        $display("PASS_TDC_ALL");
        $finish;
    end
    initial begin
        #600000;
        $fatal(1,"global timeout after %0d results",results);
    end
endmodule
