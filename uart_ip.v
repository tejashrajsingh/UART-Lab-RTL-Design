`timescale 1ns/1ps
// Full-duplex buffered UART with synchronous streaming interfaces.
module uart_ip #(
    parameter integer CLKS_PER_BIT=16, PARITY=1, STOP_BITS=1, FIFO_DEPTH=8
)(input wire clk, reset, input wire rx, output wire tx,
    input wire [7:0] tx_data, input wire tx_valid, output wire tx_ready,
    output wire [7:0] rx_data, output wire rx_valid, input wire rx_ready,
    output wire tx_busy, parity_error, framing_error, false_start,
    output wire [31:0] good_count, bad_count,
    output reg [31:0] overrun_count, output reg overrun,
    output wire [$clog2(FIFO_DEPTH+1)-1:0] tx_level, rx_level);
    wire [7:0] tx_head, decoded;
    wire tx_pending, launch, decoded_valid, rx_space;
    assign launch=tx_pending && !tx_busy;
    uart_fifo #(.DEPTH(FIFO_DEPTH)) tx_fifo(
        .clk(clk),.reset(reset),.in_data(tx_data),.in_valid(tx_valid),.in_ready(tx_ready),
        .out_data(tx_head),.out_valid(tx_pending),.out_ready(!tx_busy),.level(tx_level));
    uart_tx #(CLKS_PER_BIT,PARITY,STOP_BITS) transmitter(
        .clk(clk),.reset(reset),.start(launch),.data(tx_head),.tx(tx),.busy(tx_busy));
    uart_rx #(CLKS_PER_BIT,PARITY,STOP_BITS) receiver(
        .clk(clk),.reset(reset),.rx(rx),.data(decoded),.valid(decoded_valid),
        .parity_error(parity_error),.framing_error(framing_error),
        .good_count(good_count),.bad_count(bad_count),.false_start(false_start));
    uart_fifo #(.DEPTH(FIFO_DEPTH)) rx_fifo(
        .clk(clk),.reset(reset),.in_data(decoded),.in_valid(decoded_valid),.in_ready(rx_space),
        .out_data(rx_data),.out_valid(rx_valid),.out_ready(rx_ready),.level(rx_level));
    always @(posedge clk) begin
        if(reset) begin overrun_count<=0; overrun<=0; end
        else begin
            overrun<=decoded_valid && !rx_space;
            if(decoded_valid && !rx_space) overrun_count<=overrun_count+1'b1;
        end
    end
endmodule
