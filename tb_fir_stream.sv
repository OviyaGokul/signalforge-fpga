// Self-checking scoreboard: independent direct 8-tap convolution, not pair-folded.
`timescale 1ns/1ps
module tb_fir_stream;
    logic clk=0, rst=1, in_valid=0, out_ready=0;
    logic signed [15:0] in_sample=0;
    wire in_ready, out_valid, gain_ready, gain_valid;
    wire signed [15:0] out_sample, gain_sample;
    always #5 clk=~clk;
    fir_stream dut(.*);
    fir_stream #(.C0(16'sd16384),.C1(16'sd16384),
                 .C2(16'sd16384),.C3(16'sd16384)) gain_dut (
        .clk(clk),.rst(rst),.in_valid(in_valid),.in_ready(gain_ready),
        .in_sample(in_sample),.out_valid(gain_valid),.out_ready(out_ready),
        .out_sample(gain_sample));
    integer signed history [0:7];
    integer signed expect_normal [0:1023];
    integer signed expect_gain [0:1023];
    integer head=0, tail=0, stalls=0, sat_pos=0, sat_neg=0;
    integer k, cycle, sent=0, accepted=0;
    logic [31:0] lfsr=32'h7c1f529d;
    logic prior_stall=0;
    logic signed [15:0] prior_out, prior_gain;
    longint signed sum_normal, sum_gain;
    function automatic integer coeff(input integer tap);
        case(tap)
            0,7: coeff=1024;
            1,6: coeff=3072;
            default: coeff=6144;
        endcase
    endfunction
    function automatic integer quant(input longint signed v);
        longint signed q;
        begin
            q=v >>> 15;
            if(q>32767) quant=32767;
            else if(q< -32768) quant=-32768;
            else quant=q;
        end
    endfunction
    always @(posedge clk) begin
        if(rst) begin
            head=0; tail=0; prior_stall=0;
            for(k=0;k<8;k=k+1) history[k]=0;
        end else begin
            if(in_ready!==gain_ready || out_valid!==gain_valid)
                $fatal(1,"Handshake mismatch");
            if(prior_stall && (!out_valid || out_sample!==prior_out || gain_sample!==prior_gain))
                $fatal(1,"Output changed under backpressure");
            if(out_valid && out_ready) begin
                if(head>=tail) $fatal(1,"Unexpected output");
                if($signed(out_sample)!==expect_normal[head] || $signed(gain_sample)!==expect_gain[head])
                    $fatal(1,"Mismatch sample %0d: normal %0d expected %0d; gain %0d expected %0d",
                        head,$signed(out_sample),expect_normal[head],$signed(gain_sample),expect_gain[head]);
                head=head+1; accepted=accepted+1;
            end
            prior_stall=out_valid && !out_ready;
            if(prior_stall) begin stalls=stalls+1; prior_out=out_sample; prior_gain=gain_sample; end
            if(in_valid && in_ready) begin
                for(k=7;k>0;k=k-1) history[k]=history[k-1];
                history[0]=$signed(in_sample);
                sum_normal=0; sum_gain=0;
                for(k=0;k<8;k=k+1) begin
                    sum_normal=sum_normal+longint'(history[k])*coeff(k);
                    sum_gain=sum_gain+longint'(history[k])*16384;
                end
                expect_normal[tail]=quant(sum_normal);
                expect_gain[tail]=quant(sum_gain);
                if(expect_gain[tail]==32767) sat_pos=sat_pos+1;
                if(expect_gain[tail]==-32768) sat_neg=sat_neg+1;
                tail=tail+1;
            end
        end
    end
    initial begin
        $dumpfile("fir_stream.vcd"); $dumpvars(0,tb_fir_stream);
        repeat(3) @(negedge clk);
        rst=0;
        // Drive each accepted sample until handshake; deterministic stalls and bubbles.
        for(cycle=0;cycle<2000 && sent<256;cycle=cycle+1) begin
            @(negedge clk);
            lfsr={lfsr[30:0],lfsr[31]^lfsr[21]^lfsr[1]^lfsr[0]};
            out_ready=lfsr[3] | lfsr[4];
            in_valid=lfsr[1] | lfsr[6];
            // Directed impulse, positive/negative full scale, then pseudorandom.
            if(sent==0) in_sample=16'sd32767;
            else if(sent<12) in_sample=16'sd0;
            else if(sent<28) in_sample=16'sh7fff;
            else if(sent<44) in_sample=16'sh8000;
            else in_sample=lfsr[31:16];
            @(posedge clk);
            if(in_valid && in_ready) sent=sent+1;
            // Keep a valid item stable if not accepted: resolve before advancing.
            while(in_valid && !in_ready) begin
                @(negedge clk); out_ready=1;
                @(posedge clk); if(in_valid && in_ready) sent=sent+1;
            end
        end
        @(negedge clk); in_valid=0; out_ready=1;
        repeat(4) @(negedge clk);
        if(sent!=256 || accepted!=256 || head!=tail || stalls==0 || sat_pos==0 || sat_neg==0)
            $fatal(1,"Coverage incomplete: sent=%0d received=%0d stalls=%0d saturation=%0d/%0d",
                sent,accepted,stalls,sat_pos,sat_neg);
        $display("PASS: %0d input/output transactions; 2 coefficient sets; %0d stalled cycles; saturation +%0d/-%0d",
            accepted,stalls,sat_pos,sat_neg);
        $finish;
    end
endmodule

