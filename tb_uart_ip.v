`timescale 1ns/1ps
module tb_uart_ip;
    localparam N=16,D=4;
    reg clk=0; always #5 clk=~clk;
    reg reset=1,tx_valid=0,rx_ready=0;
    reg [7:0] tx_data=0;
    wire tx,tx_ready,rx_valid,tx_busy,pe,fe,fs,overrun;
    wire [7:0] rx_data;
    wire [31:0] good,bad,dropped;
    wire [$clog2(D+1)-1:0] tx_level,rx_level;
    uart_ip #(N,1,1,D) dut(.clk(clk),.reset(reset),.rx(tx),.tx(tx),
        .tx_data(tx_data),.tx_valid(tx_valid),.tx_ready(tx_ready),
        .rx_data(rx_data),.rx_valid(rx_valid),.rx_ready(rx_ready),.tx_busy(tx_busy),
        .parity_error(pe),.framing_error(fe),.false_start(fs),.good_count(good),.bad_count(bad),
        .overrun_count(dropped),.overrun(overrun),.tx_level(tx_level),.rx_level(rx_level));
    integer received=0,base=0, i, overrun_pulses=0, backpressure=0;
    always @(posedge clk) if(!reset) begin
        if(pe || fe || fs) $fatal(1,"Unexpected serial error");
        if(overrun) overrun_pulses=overrun_pulses+1;
        if(tx_valid && !tx_ready) backpressure=backpressure+1;
        if(rx_valid && rx_ready) begin
            if(rx_data!==((base+received)&8'hFF)) $fatal(1,"FIFO order expected %h got %h",(base+received)&8'hFF,rx_data);
            received=received+1;
        end
        if(tx_level>D || rx_level>D) $fatal(1,"FIFO overflow");
    end
    task enqueue(input [7:0] d);
        begin
            @(negedge clk); tx_data=d; tx_valid=1;
            @(posedge clk); while(!tx_ready) @(posedge clk);
            @(negedge clk); tx_valid=0;
        end
    endtask
    initial begin
        $dumpfile("uart_ip.vcd"); $dumpvars(0,tb_uart_ip);
        repeat(4) @(negedge clk); reset=0; rx_ready=1;
        for(i=0;i<32;i=i+1) enqueue(i[7:0]);
        wait(received==32); repeat(5) @(negedge clk);
        if(good!=32 || bad!=0 || dropped!=0 || backpressure==0) $fatal(1,"Burst checks failed");
        // Stall consumer: retain first four bytes, drop next three.
        rx_ready=0; base=100; received=0;
        for(i=100;i<107;i=i+1) enqueue(i[7:0]);
        wait(!tx_busy && tx_level==0); repeat(8) @(negedge clk);
        if(rx_level!=D || dropped!=3 || overrun_pulses!=3 || good!=39) $fatal(1,"Overrun accounting failed");
        rx_ready=1; wait(received==D); repeat(4) @(negedge clk);
        if(rx_valid || rx_level!=0) $fatal(1,"Drain failed");
        // Ensure the next valid frame is accepted after draining.
        base=200; received=0; enqueue(8'd200);
        wait(received==1); repeat(4) @(negedge clk);
        if(good!=40 || dropped!=3) $fatal(1,"Recovery failed");
        reset=1; repeat(3) @(negedge clk);
        if(tx_level!=0 || rx_level!=0 || good!=0 || dropped!=0 || tx_busy) $fatal(1,"Reset failed");
        $display("PASS buffered IP: 32-byte burst, backpressure, 3 overruns, drain, recovery, reset"); $finish;
    end
    initial begin #2000000; $fatal(1,"Timeout"); end
endmodule
