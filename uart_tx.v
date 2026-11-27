`timescale 1ns/1ps
// UART serializer. PARITY: 0=none, 1=even, 2=odd. STOP_BITS: 1 or 2.
module uart_tx #(
    parameter integer CLKS_PER_BIT=16,
    parameter integer PARITY=1,
    parameter integer STOP_BITS=1
)(input wire clk, reset, start, input wire [7:0] data,
  output reg tx, busy);
    localparam integer FRAME_BITS=9+(PARITY!=0)+STOP_BITS;
    localparam integer CW=$clog2(CLKS_PER_BIT);
    reg [FRAME_BITS-1:0] frame;
    reg [CW-1:0] count;
    reg [3:0] idx;
    wire parity_bit=(^data) ^ (PARITY==2);
    always @(posedge clk) begin
        if(reset) begin
            tx<=1; busy<=0; count<=0; idx<=0; frame<=0;
        end else if(!busy) begin
            tx<=1;
            if(start) begin
                if(PARITY==0) frame<={{STOP_BITS{1'b1}},data,1'b0};
                else frame<={{STOP_BITS{1'b1}},parity_bit,data,1'b0};
                tx<=0; busy<=1; count<=0; idx<=0;
            end
        end else if(count==CLKS_PER_BIT-1) begin
            count<=0;
            if(idx==FRAME_BITS-1) begin busy<=0; tx<=1; end
            else begin idx<=idx+1'b1; tx<=frame[idx+1'b1]; end
        end else count<=count+1'b1;
    end
endmodule
