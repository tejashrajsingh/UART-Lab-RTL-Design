`timescale 1ns/1ps
// Synchronous ready/valid FIFO, including simultaneous push/pop at full.
// DEPTH >= 2, arbitrary integer depth. Read data is meaningful only when valid.
module uart_fifo #(parameter integer DEPTH=8, WIDTH=8)(
    input wire clk, reset,
    input wire [WIDTH-1:0] in_data, input wire in_valid, output wire in_ready,
    output wire [WIDTH-1:0] out_data, output wire out_valid, input wire out_ready,
    output reg [$clog2(DEPTH+1)-1:0] level
);
    localparam integer PW=$clog2(DEPTH);
    reg [WIDTH-1:0] mem [0:DEPTH-1];
    reg [PW-1:0] wr_ptr, rd_ptr;
    wire pop=out_valid && out_ready;
    wire push=in_valid && in_ready;
    assign out_valid=(level!=0);
    assign in_ready=(level<DEPTH)||pop;
    assign out_data=mem[rd_ptr];
    always @(posedge clk) begin
        if(reset) begin wr_ptr<=0; rd_ptr<=0; level<=0; end
        else begin
            if(push) begin
                mem[wr_ptr]<=in_data;
                wr_ptr<=(wr_ptr==DEPTH-1)?0:wr_ptr+1'b1;
            end
            if(pop) rd_ptr<=(rd_ptr==DEPTH-1)?0:rd_ptr+1'b1;
            case({push,pop})
                2'b10: level<=level+1'b1;
                2'b01: level<=level-1'b1;
                default: level<=level;
            endcase
        end
    end
endmodule
