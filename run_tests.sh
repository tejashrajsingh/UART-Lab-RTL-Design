#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
for parity in 0 1 2; do
  for stops in 1 2; do
    for clocks in 16 17; do
      tag="p${parity}_s${stops}_n${clocks}"
      iverilog -g2012 -Wall -s tb_uart -Ptb_uart.PARITY="$parity" -Ptb_uart.STOP_BITS="$stops" -Ptb_uart.N="$clocks" -o "build/$tag" uart_tx.v uart_rx.v tb_uart.v
      (cd build; vvp "$tag"; mv uart.vcd "$tag.vcd")
    done
  done
done
iverilog -g2012 -Wall -s tb_uart_ip -o build/ip uart_tx.v uart_rx.v uart_fifo.v uart_ip.v tb_uart_ip.v
(cd build; vvp ip)
iverilog -g2012 -Wall -s tb_fifo -o build/fifo uart_fifo.v tb_fifo.v
(cd build; vvp fifo)
