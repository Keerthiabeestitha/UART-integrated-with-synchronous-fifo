`timescale 1ns / 1ps

module uart_top #(
  parameter CLKS_PER_BIT = 16,
  parameter FIFO_AW      = 4,     // Depth = 2^4 = 16 bytes
  parameter PARITY_ODD   = 1'b0   // 0 = Even parity (8E1), 1 = Odd parity (8O1)
)(
  input  wire       clk,
  input  wire       rst,

  // Physical UART Serial Pins
  input  wire       rx,
  output wire       tx,

  // TX FIFO Interface (Write bytes here to send over UART)
  input  wire       tx_wr_en,
  input  wire [7:0] tx_wr_data,
  output wire       tx_full,
  output wire       tx_empty,

  // RX FIFO Interface (Read received UART bytes from here)
  input  wire       rx_rd_en,
  output wire [7:0] rx_rd_data,
  output wire       rx_full,
  output wire       rx_empty,

  // Status / Error Flags
  output wire       tx_busy,
  output wire       rx_parity_err,
  output wire       rx_frame_err
);

  // =========================================================================
  // 1. TX Path: TX FIFO -> Latency Glue -> UART Transmitter
  // =========================================================================
  wire [7:0] tx_fifo_rdata;
  reg        tx_start_d;

  // Pop one byte from TX FIFO whenever data is queued and transmitter is idle
  wire tx_fifo_rd = !tx_empty && !tx_busy && !tx_start_d;

  // Delay start pulse by 1 clock cycle to match FIFO's 1-cycle read latency
  always @(posedge clk) begin
    if (rst)
      tx_start_d <= 1'b0;
    else
      tx_start_d <= tx_fifo_rd;
  end

  fifo #(
    .WIDTH(8),
    .AW   (FIFO_AW)
  ) u_tx_fifo (
    .clk     (clk),
    .rst     (rst),
    .wr_en   (tx_wr_en),
    .wr_data (tx_wr_data),
    .rd_en   (tx_fifo_rd),
    .rd_data (tx_fifo_rdata),
    .full    (tx_full),
    .empty   (tx_empty)
  );

  uart_tx #(
    .CLKS_PER_BIT(CLKS_PER_BIT),
    .PARITY_ODD  (PARITY_ODD)
  ) u_uart_tx (
    .clk   (clk),
    .rst   (rst),
    .start (tx_start_d),
    .data  (tx_fifo_rdata),
    .tx    (tx),
    .busy  (tx_busy)
  );

  // =========================================================================
  // 2. RX Path: UART Receiver -> RX FIFO
  // =========================================================================
  wire [7:0] rx_byte;
  wire       rx_valid;

  uart_rx #(
    .CLKS_PER_BIT(CLKS_PER_BIT),
    .PARITY_ODD  (PARITY_ODD)
  ) u_uart_rx (
    .clk        (clk),
    .rst        (rst),
    .rx         (rx),
    .data       (rx_byte),
    .valid      (rx_valid),
    .parity_err (rx_parity_err),
    .frame_err  (rx_frame_err)
  );

  fifo #(
    .WIDTH(8),
    .AW   (FIFO_AW)
  ) u_rx_fifo (
    .clk     (clk),
    .rst     (rst),
    .wr_en   (rx_valid),
    .wr_data (rx_byte),
    .rd_en   (rx_rd_en),
    .rd_data (rx_rd_data),
    .full    (rx_full),
    .empty   (rx_empty)
  );

endmodule