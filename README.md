# UART-Lab | Buffered UART RTL IP

**Configurable full-duplex serial controller with fault diagnostics, FIFO buffering and self-checking verification.**

![Verilog](https://img.shields.io/badge/HDL-Verilog-1467ad) ![Modes](https://img.shields.io/badge/framing-6%20modes-138a83) ![FIFO](https://img.shields.io/badge/interface-ready%2Fvalid-7957a8) ![Tools](https://img.shields.io/badge/tools-Icarus%20%7C%20Yosys-d88132)

![UART-Lab architecture and reference timing diagram](uart_preview.png)

## Why this project?

A UART must do more than serialize bytes: it must tolerate an asynchronous input, detect corrupted frames, handle bursts and expose meaningful error information to a host. UART-Lab implements those functions as reusable RTL blocks for FPGA/ASIC-oriented digital design practice. No physical board is required to run the simulation.

## Features

- Independent transmitter and receiver supporting **8N1, 8N2, 8E1, 8E2, 8O1 and 8O2**.
- Configurable integer clocks per bit; LSB-first transmission and idle-high line.
- Two-flop RX synchronizer, half-bit start qualification, center-of-bit sampling and framing-error recovery.
- Configurable TX/RX synchronous FIFOs with ready/valid handshakes, occupancy and simultaneous push/pop support.
- Parity, framing, false-start and receive-overrun pulses; 32-bit good, bad and overrun counters.
- Self-checking Verilog testbenches, VCD waveform export and GitHub Actions regression/synthesis workflow.

## Architecture

| RTL module | Responsibility |
|---|---|
| `uart_tx.v` | Serialize start, data, optional parity and stop bits |
| `uart_rx.v` | Synchronize RX, qualify start, sample and check framing |
| `uart_fifo.v` | Synchronous circular FIFO with occupancy tracking |
| `uart_ip.v` | Full-duplex integration, buffering and overrun accounting |

The transmitter and receiver are independent and can operate concurrently. The TX FIFO decouples the source from serial timing; the RX FIFO retains valid received bytes until the consumer accepts them. Invalid frames are discarded. When RX is full and no read frees space, the newest decoded byte is dropped and an overrun is counted.

## Configuration

| Parameter | Default | Meaning |
|---|---:|---|
| `CLKS_PER_BIT` | 16 | Integer clock cycles per bit (use >= 8) |
| `PARITY` | 1 | 0 = none, 1 = even, 2 = odd |
| `STOP_BITS` | 1 | 1 or 2 |
| `FIFO_DEPTH` | 8 | Bytes per FIFO (>= 2; non-power-of-two supported) |

For a 50 MHz system clock and a target of 115200 baud, set `CLKS_PER_BIT=434`. The actual baud is 50,000,000 / 434 = approximately 115207.37 baud. The default value 16 is intended for fast simulation rather than a particular physical baud rate.

For 8E1, each frame carries 8 payload bits in 11 serial bit periods (one start, eight data, one parity, one stop). Ideal wire efficiency is 8/11 ≈ 72.7%; the buffered TX implementation adds a clock-cycle gap between frames.

### Host interface (`uart_ip`)

| Signal | Description |
|---|---|
| `clk`, `reset` | Single clock, active-high synchronous reset |
| `rx`, `tx` | Logic-level asynchronous serial input/output |
| `tx_data[7:0]`, `tx_valid`, `tx_ready` | Enqueue on a rising edge with valid and ready asserted |
| `rx_data[7:0]`, `rx_valid`, `rx_ready` | Dequeue on a rising edge with valid and ready asserted |
| `tx_busy` | Serializer active (FIFO may also contain pending bytes) |
| `tx_level`, `rx_level` | FIFO occupancy, excluding TX byte being serialized |
| `parity_error`, `framing_error`, `false_start`, `overrun` | One-clock diagnostic pulses |
| `good_count`, `bad_count`, `overrun_count` | Wrapping counters, cleared by reset |

`good_count` includes correctly decoded frames that are subsequently dropped because the RX FIFO is full; `bad_count` counts malformed completed frames once even if both parity and framing are wrong. False starts are signaled separately. Hold TX data stable while valid is asserted and ready is low. RX data is meaningful only when RX valid is high.

## Run the verification

Install Icarus Verilog (`iverilog`, `vvp`) and optionally GTKWave. Run from the repository root:

```bash
bash run_tests.sh
```

The script compiles all 6 framing modes at two clock-divider settings (16 and 17), runs the FIFO and buffered-IP benches, and saves actual simulation waveforms in `build/`. On Windows, use WSL with Icarus installed, or run individual commands from a terminal with Icarus on PATH:

```bash
iverilog -g2012 -s tb_uart -o sim uart_tx.v uart_rx.v tb_uart.v
vvp sim
```

Open the resulting `uart.vcd` in GTKWave to inspect `tx`, `rx`, `busy`, `data`, `valid`, error pulses and counters. In Vivado, add the four RTL files as design sources and `tb_uart.v`, `tb_uart_ip.v`, `tb_fifo.v` as simulation sources; select the appropriate testbench as simulation top.

### Verification plan

| Test | Intended coverage |
|---|---|
| Core regression | 256 byte patterns per framing mode and divider; independent TX bit-center checks |
| Fault injection | Bad parity, bad stop bits, combined faults, false-start glitch, recovery |
| Reset | Abort an active frame and clear diagnostics |
| Buffered loopback | 32-byte burst, ordering, TX backpressure, RX stall and overrun recovery |
| FIFO unit bench | Full/empty, simultaneous full pop/push, non-power-of-two pointer wrap |
| Reference model | Independent wire-format encode/decode checks for clean and corrupt frames |

The HDL regression targets 3,072 exhaustive byte loopbacks, plus directed checks. These are planned test cases, not measured coverage. The Python reference model is independent of the HDL and was executed successfully: **6,400 protocol cases passed** (1,536 clean, 1,024 parity faults, 2,304 stop faults, 1,536 combined faults).

```bash
python reference_model.py --test
python reference_model.py --byte 0xA7 --parity 1 --stops 1
```

### Continuous integration

The `.github/workflows/ci.yml` workflow installs Icarus and Yosys, runs the reference model and RTL regression, checks generic-cell synthesis, and publishes VCD files and the synthesis log as a downloadable artifact under the Actions run. The workflow must be uploaded at its original path. Review the actual Actions results before reporting simulation or synthesis as passed.

## Example: even parity fault

For `0xA7`, the LSB-first sequence is `1 1 1 0 0 1 0 1`. There are five ones, so even parity requires a parity bit of 1. Flipping it to zero makes the receiver reject the frame and assert `parity_error`. The preview above illustrates this expected behavior; it is generated from the Python reference model, not captured RTL output.

## Repository layout

```text
uart_tx.v            # serializer
uart_rx.v            # receiver and diagnostics
uart_fifo.v          # synchronous FIFO
uart_ip.v            # buffered full-duplex top
tb_uart.v           # core verification
tb_uart_ip.v        # integration verification
tb_fifo.v           # FIFO unit verification
run_tests.sh         # HDL regression
reference_model.py   # independent wire-format oracle
generate_preview.py  # optional preview regeneration (Matplotlib)
uart_preview.png     # architecture and reference timing
.github/workflows/ci.yml
docs/STARTER.md     # supplied starter documentation
```

## Validation status and limitations

- The reference model ran successfully during packaging. Icarus Verilog and Yosys were unavailable in that environment; RTL compilation, simulation and synthesis are **not yet independently confirmed**. GitHub Actions is configured to perform these checks after upload.
- This is logic-level UART, not an RS-232 voltage-level interface. No FPGA board, pin constraints, static timing closure, metastability MTBF or baud mismatch tolerance has been measured. The single center sample is not a majority-vote oversampling filter.
- Configuration is elaboration-time, not runtime. No RTS/CTS, AXI bus adapter or fractional baud generator is included. Counters wrap on overflow.

## Acknowledgements

Extended from the supplied AI-assisted UART RTL starter with AI assistance for configurable framing, FIFO integration, additional testbenches, documentation and the reference model. The supplied archive contains no upstream repository URL or license; original documentation is retained in `docs/STARTER.md`. Verify any upstream licensing and credit requirements before public distribution. No license is asserted here for third-party code.
