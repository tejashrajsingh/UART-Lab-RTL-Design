`timescale 1ns/1ps
module tb_fifo;
    reg clk=0; always #5 clk=~clk;
    reg reset=1,iv=0,orr=0;
    reg [7:0] din=0;
    wire [7:0] dout; wire ir,ov; wire [1:0] level;
    uart_fifo #(.DEPTH(3)) dut(clk,reset,din,iv,ir,dout,ov,orr,level);
    task cycle(input bit push,input bit pop,input [7:0] d,input [7:0] expect_d,input bit want_ready);
        begin
            @(negedge clk); iv=push; orr=pop; din=d;
            #1; if(ir!==want_ready) $fatal(1,"Unexpected ready");
            if(pop && (!ov || dout!==expect_d)) $fatal(1,"FIFO data mismatch");
            @(posedge clk); #1;
        end
    endtask
    initial begin
        repeat(3) @(negedge clk); reset=0;
        cycle(1,0,8'h11,0,1); cycle(1,0,8'h22,0,1); cycle(1,0,8'h33,0,1);
        if(level!=3) $fatal(1,"Full level mismatch");
        cycle(1,0,8'hFF,0,0); // full: reject
        cycle(1,1,8'h44,8'h11,1); // full: simultaneous pop/push, pointer wraps
        if(level!=3) $fatal(1,"Simultaneous count mismatch");
        cycle(0,1,0,8'h22,1); cycle(0,1,0,8'h33,1); cycle(0,1,0,8'h44,1);
        if(ov || level!=0) $fatal(1,"Empty mismatch");
        $display("PASS FIFO: full, rejection, simultaneous push/pop, non-power-of-two wrap"); $finish;
    end
    initial begin #10000; $fatal(1,"Timeout"); end
endmodule
