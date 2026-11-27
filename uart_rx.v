`timescale 1ns/1ps
// Two-flop synchronizer + start qualification + center-of-bit sampling.
module uart_rx #(
    parameter integer CLKS_PER_BIT=16,
    parameter integer PARITY=1,
    parameter integer STOP_BITS=1
)(input wire clk, reset, rx, output reg [7:0] data,
  output reg valid, parity_error, framing_error,
  output reg [31:0] good_count, bad_count,
  output reg false_start);
    localparam [2:0] IDLE=0, START=1, DATA=2, CHECK_PARITY=3, STOP=4, RECOVER=5;
    localparam integer CW=$clog2(CLKS_PER_BIT);
    (* ASYNC_REG = "TRUE" *) reg s1,s2;
    reg [2:0] state;
    reg [CW-1:0] count;
    reg [2:0] idx;
    reg [7:0] shift;
    reg pbad, sbad, stop_idx;
    always @(posedge clk) begin
        if(reset) begin s1<=1; s2<=1; end
        else begin s1<=rx; s2<=s1; end
    end
    always @(posedge clk) begin
        if(reset) begin
            state<=IDLE; count<=0; idx<=0; shift<=0; data<=0;
            valid<=0; parity_error<=0; framing_error<=0; false_start<=0;
            pbad<=0; sbad<=0; stop_idx<=0; good_count<=0; bad_count<=0;
        end else begin
            valid<=0; parity_error<=0; framing_error<=0; false_start<=0;
            case(state)
                IDLE: if(!s2) begin
                    count<=CLKS_PER_BIT/2-1; state<=START;
                    pbad<=0; sbad<=0; stop_idx<=0;
                end
                START: if(count==0) begin
                    if(!s2) begin state<=DATA; count<=CLKS_PER_BIT-1; idx<=0; end
                    else begin state<=IDLE; false_start<=1; end
                end else count<=count-1'b1;
                DATA: if(count==0) begin
                    shift[idx]<=s2; count<=CLKS_PER_BIT-1;
                    if(idx==7) state<=(PARITY==0)?STOP:CHECK_PARITY;
                    else idx<=idx+1'b1;
                end else count<=count-1'b1;
                CHECK_PARITY: if(count==0) begin
                    pbad<=s2!=((^shift) ^ (PARITY==2));
                    state<=STOP; count<=CLKS_PER_BIT-1;
                end else count<=count-1'b1;
                STOP: if(count==0) begin
                    if(STOP_BITS==2 && !stop_idx) begin
                        sbad<=!s2; stop_idx<=1; count<=CLKS_PER_BIT-1;
                    end else begin
                        data<=shift; parity_error<=pbad; framing_error<=sbad|!s2;
                        if(!pbad && !sbad && s2) begin valid<=1; good_count<=good_count+1'b1; end
                        else bad_count<=bad_count+1'b1;
                        state<=s2?IDLE:RECOVER;
                    end
                end else count<=count-1'b1;
                RECOVER: if(s2) state<=IDLE;
                default: state<=IDLE;
            endcase
        end
    end
endmodule
