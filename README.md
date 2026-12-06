
# UART Communication System with FIFO Buffering

## Overview

Designed and implemented a UART (Universal Asynchronous Receiver-Transmitter) communication system in Verilog with independent Transmit (TX) and Receive (RX) paths, each integrated with a 16-byte synchronous FIFO buffer.

The design supports 8-bit data transmission with configurable even/odd parity and one stop bit. A loopback testbench is used to verify data transmission, FIFO operation, and error detection.

## Architecture

The system consists of the following modules:

- **UART Transmitter (`uart_tx.v`):** Serializes 8-bit parallel data and transmits it using UART framing with start, parity, and stop bits.
- **UART Receiver (`uart_rx.v`):** Receives serial data, samples bits at their centers, reconstructs the original byte, and checks parity and framing errors.
- **Synchronous FIFO (`fifo.v`):** Implements a parameterized FIFO buffer with configurable data width and address width. Uses read/write pointers with an additional wrap-around bit for full/empty detection.
- **Top Module (`uart_top.v`):** Integrates the TX FIFO, UART transmitter, UART receiver, and RX FIFO to provide buffered bidirectional communication.
- **Testbench (`tb_uart_top.v`):** Performs simulation-based verification using loopback communication and fault injection.

## Key Features

- 8-bit UART data transmission (LSB first).
- Configurable even and odd parity (8E1 / 8O1).
- Single stop-bit UART framing.
- Independent 16-byte TX and RX FIFO buffers.
- Synchronous FIFO with full and empty flag generation.
- Two-stage synchronizer for the asynchronous RX input.
- Mid-bit sampling for reliable data reception.
- Parity error and framing error detection.
- Loopback-based functional verification.
- Fault injection to verify error detection and rejection of corrupted frames.

## Design Parameters

| Parameter | Value | Description |
|---|---:|---|
| Clock frequency | 100 MHz (testbench) | System clock |
| CLKS_PER_BIT | 16 (testbench) | Clock cycles per UART bit |
| Data width | 8 bits | UART payload |
| FIFO address width | 4 | FIFO depth = 16 |
| Parity | Even / Odd | Configurable |
| Stop bits | 1 | UART framing |

**Note:** `CLKS_PER_BIT` is configurable. The testbench uses 16 clock cycles per bit to accelerate simulation.

## Verification and Testing

The design is verified using a Verilog testbench with the following test scenarios:

1. **Loopback Data Transfer:** Transmits multiple bytes through the TX FIFO and UART transmitter, receives them through the UART receiver, and checks the received data against expected values.

2. **FIFO Full Flag:** Tests FIFO capacity and verifies the full flag when the buffer reaches its capacity.

3. **Framing Error Detection:** Introduces an invalid stop bit and checks whether the receiver detects the framing error and rejects the corrupted frame.

4. **Parity Error Detection:** Injects a bit error into the serial data stream and verifies parity error detection and rejection of the corrupted byte.

The testbench also generates a VCD waveform file for signal-level debugging.


## Project Structure

```text
uart_26
│
├── fifo.v
├── uart_tx.v
├── uart_rx.v
├── uart_top.v
├── tb_uart_top.v
│
├── simulation_waveform      (Generated after simulation)
└── README.md
```

## Tools Used

- **HDL:** Verilog
- **Simulation and Verification:** Xilinx Vivado
- **Design and Debugging:** Vivado Simulator (XSim)
  

## How to Run the Project (Vivado)

### 1. Create a Vivado Project
- Open Xilinx Vivado.
- Select **Create Project**.
- Enter the project name as `uart_26`.
- Select **RTL Project**.
- Add the following Verilog design files:
  - `fifo.v`
  - `uart_tx.v`
  - `uart_rx.v`
  - `uart_top.v`

### 2. Add Testbench
- Add `tb_uart_top.v` under Simulation Sources.
- Set `tb_uart_top` as the simulation top module.

### 3. Run Simulation
- Open **Flow Navigator → Simulation**.
- Select **Run Simulation → Run Behavioral Simulation**.
- Observe the simulation output in the Tcl Console.
- Check the waveforms to verify UART transmission, reception, FIFO operation, and error detection.

### 4. Verify Results
Check the following:
- Correct transmission and reception of data.
- Proper FIFO read/write operation.
- FIFO full and empty flag behavior.
- Parity error detection.
- Framing error detection.

The simulation can be debugged using Vivado's waveform viewer and simulation console.


## Learning Outcomes

- Understanding UART serial communication and framing.
- Designing parameterized synchronous FIFOs.
- Implementing FSM-based transmitter and receiver architectures.
- Handling asynchronous serial inputs using synchronizers.
- Implementing parity generation and error detection.
- Developing self-checking simulation testbenches and debugging waveforms.

