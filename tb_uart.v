`timescale 1ns/1ps
module tb_uart;
    parameter integer PARITY=1, STOP_BITS=1, N=16;
    reg clk=0; always #5 clk=~clk;
    reg reset=1,start=0,manual=0,serial=1;
    reg [7:0] txdata=0, expected=0;
    wire tx,busy,rx=manual?serial:tx;
    wire [7:0] data;
    wire valid,pe,fe,fs;
    wire [31:0] good,bad;
    uart_tx #(N,PARITY,STOP_BITS) u1(clk,reset,start,txdata,tx,busy);
    uart_rx #(N,PARITY,STOP_BITS) u2(clk,reset,rx,data,valid,pe,fe,good,bad,fs);
    integer seen=0,pseen=0,fseen=0,glitches=0,i;
    always @(posedge clk) begin
        if(!reset) begin
            if(valid) begin
                if(data!==expected) $fatal(1,"RX expected %h got %h",expected,data);
                seen=seen+1;
            end
            if(pe) pseen=pseen+1;
            if(fe) fseen=fseen+1;
            if(fs) glitches=glitches+1;
        end
    end
    task check_bit(input bit b);
        begin if(tx!==b) $fatal(1,"TX bit mismatch: expected %b got %b",b,tx); end
    endtask
    task send(input [7:0] d);
        integer j;
        begin
            @(negedge clk); expected=d; txdata=d; start=1;
            @(negedge clk); start=0;
            repeat(N/2) @(negedge clk); check_bit(0);
            for(j=0;j<8;j=j+1) begin repeat(N) @(negedge clk); check_bit(d[j]); end
            if(PARITY!=0) begin repeat(N) @(negedge clk); check_bit((^d)^(PARITY==2)); end
            for(j=0;j<STOP_BITS;j=j+1) begin repeat(N) @(negedge clk); check_bit(1); end
            wait(!busy); repeat(4) @(negedge clk);
        end
    endtask
    task bit_out(input bit b);
        begin serial=b; repeat(N) @(negedge clk); end
    endtask
    task inject(input [7:0] d,input bit corrupt_parity,input integer bad_stop);
        integer j;
        begin
            @(negedge clk); manual=1; expected=d; bit_out(0);
            for(j=0;j<8;j=j+1) bit_out(d[j]);
            if(PARITY!=0) bit_out((^d)^(PARITY==2)^corrupt_parity);
            for(j=0;j<STOP_BITS;j=j+1) bit_out(j!=bad_stop);
            bit_out(1); repeat(4) @(negedge clk);
        end
    endtask
    initial begin
        $dumpfile("uart.vcd"); $dumpvars(0,tb_uart);
        repeat(4) @(negedge clk); reset=0;
        // Exhaustive loopback plus independent TX bit-center checks.
        for(i=0;i<256;i=i+1) send(i[7:0]);
        // Independent serial source, deliberately corrupt parity/stop bits.
        if(PARITY!=0) inject(8'hA5,1,-1);
        inject(8'h5A,0,0);
        if(PARITY!=0) inject(8'h33,1,STOP_BITS-1);
        if(STOP_BITS==2) inject(8'hC3,0,1);
        // Narrow start glitch, followed by a valid frame to check recovery.
        @(negedge clk); serial=0; repeat(2) @(negedge clk); serial=1;
        repeat(2*N) @(negedge clk);
        inject(8'h96,0,-1);
        if(seen!=257 || good!=257 || glitches!=1 ||
           pseen!=(PARITY==0?0:2) ||
           fseen!=(1+(PARITY!=0)+(STOP_BITS==2)) ||
           bad!=(1+2*(PARITY!=0)+(STOP_BITS==2)))
            $fatal(1,"Diagnostics mismatch good=%0d bad=%0d pe=%0d fe=%0d glitch=%0d",good,bad,pseen,fseen,glitches);
        // Reset in the middle of a frame: outputs/counters must clear.
        @(negedge clk); manual=0; txdata=8'hFF; start=1;
        @(negedge clk); start=0; repeat(2*N) @(negedge clk); reset=1;
        repeat(3) @(negedge clk);
        if(busy || !tx || valid || good!=0 || bad!=0) $fatal(1,"Reset failed");
        $display("PASS core parity=%0d stop=%0d clocks=%0d: 256 loopbacks + fault/recovery/reset",PARITY,STOP_BITS,N);
        $finish;
    end
    initial begin #10000000; $fatal(1,"Timeout"); end
endmodule
