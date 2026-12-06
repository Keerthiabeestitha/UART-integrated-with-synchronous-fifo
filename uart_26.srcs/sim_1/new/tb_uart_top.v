`timescale 1ns / 1ps

module tb_uart_top;

  localparam CLK_PERIOD   = 10;    // 100 MHz clock (10 ns period)
  localparam CLKS_PER_BIT = 16;    // Fast baud rate for quick simulation
  localparam FIFO_AW      = 4;     // 16-byte FIFO depth
  localparam PARITY_ODD   = 1'b0;  // 0 = Even parity (8E1), 1 = Odd parity (8O1)

  reg        clk;
  reg        rst;

  // Serial loopback line & fault-injection logic
  wire       tx_serial;
  reg        inject_frame_err;
  reg        flip_bit;
  wire       rx_serial = inject_frame_err ? 1'b0 : (tx_serial ^ flip_bit);

  // TX FIFO interface
  reg        tx_wr_en;
  reg  [7:0] tx_wr_data;
  wire       tx_full;
  wire       tx_empty;

  // RX FIFO interface
  reg        rx_rd_en;
  wire [7:0] rx_rd_data;
  wire       rx_full;
  wire       rx_empty;

  // Status flags
  wire       tx_busy;
  wire       rx_parity_err;
  wire       rx_frame_err;

  // Sticky flag to capture 1-cycle rx_parity_err pulse
  reg        parity_err_seen;
  always @(posedge clk) begin
    if (rst)
      parity_err_seen <= 1'b0;
    else if (rx_parity_err)
      parity_err_seen <= 1'b1;
  end

  // Instantiate Top-Level UART + FIFOs
  uart_top #(
    .CLKS_PER_BIT(CLKS_PER_BIT),
    .FIFO_AW     (FIFO_AW),
    .PARITY_ODD  (PARITY_ODD)
  ) dut (
    .clk           (clk),
    .rst           (rst),
    .rx            (rx_serial),
    .tx            (tx_serial),
    .tx_wr_en      (tx_wr_en),
    .tx_wr_data    (tx_wr_data),
    .tx_full       (tx_full),
    .tx_empty      (tx_empty),
    .rx_rd_en      (rx_rd_en),
    .rx_rd_data    (rx_rd_data),
    .rx_full       (rx_full),
    .rx_empty      (rx_empty),
    .tx_busy       (tx_busy),
    .rx_parity_err (rx_parity_err),
    .rx_frame_err  (rx_frame_err)
  );

  // Clock generation
  initial clk = 1'b0;
  always #(CLK_PERIOD / 2) clk = ~clk;

  // Test data storage
  reg [7:0] test_vec [0:3];
  integer   i;
  integer   err_count;

  // Task: Write 1 byte into TX FIFO
  task write_tx_fifo(input [7:0] byte_in);
    begin
      @(posedge clk);
      #1;
      tx_wr_en   = 1'b1;
      tx_wr_data = byte_in;
      @(posedge clk);
      #1;
      tx_wr_en   = 1'b0;
    end
  endtask

  // Task: Read 1 byte from RX FIFO (accounts for 1-cycle registered rd_data latency)
  task read_and_check_rx_fifo(input [7:0] expected_byte);
    begin
      wait (!rx_empty);
      @(posedge clk);
      #1;
      rx_rd_en = 1'b1;
      @(posedge clk);
      #1;
      rx_rd_en = 1'b0;
      if (rx_rd_data !== expected_byte) begin
        $display("[FAIL] Time %0t: Expected 0x%02h, got 0x%02h", $time, expected_byte, rx_rd_data);
        err_count = err_count + 1;
      end else begin
        $display("[PASS] Time %0t: Received expected byte 0x%02h", $time, rx_rd_data);
      end
    end
  endtask

  // Main stimulus sequence
  initial begin
    $dumpfile("uart_top_tb.vcd");
    $dumpvars(0, tb_uart_top);

    err_count        = 0;
    rst              = 1'b1;
    tx_wr_en         = 1'b0;
    tx_wr_data       = 8'h00;
    rx_rd_en         = 1'b0;
    inject_frame_err = 1'b0;
    flip_bit         = 1'b0;

    test_vec[0] = 8'hA1;
    test_vec[1] = 8'h55;
    test_vec[2] = 8'hC3;
    test_vec[3] = 8'h7E;

    // 1. Apply Reset
    repeat (5) @(posedge clk);
    #1 rst = 1'b0;
    repeat (5) @(posedge clk);

    // 2. Burst-write 4 bytes into TX FIFO back-to-back
    $display("--- Test 1: Burst Loopback Transfer (4 Bytes with Parity) ---");
    for (i = 0; i < 4; i = i + 1) begin
      write_tx_fifo(test_vec[i]);
    end

    for (i = 0; i < 4; i = i + 1) begin
      read_and_check_rx_fifo(test_vec[i]);
    end

    if (parity_err_seen) begin
      $display("[FAIL] Unexpected parity error during normal transfer");
      err_count = err_count + 1;
    end

    wait (!tx_busy && tx_empty);
    repeat (20) @(posedge clk);

    // 3. Test TX FIFO Full Flag (fill all 16 entries without reading RX)
    $display("--- Test 2: TX FIFO Full Flag Check ---");
    for (i = 0; i < (1 << FIFO_AW); i = i + 1) begin
      write_tx_fifo(8'h10 + i[7:0]);
    end
    write_tx_fifo(8'hFF);

    if (tx_full !== 1'b1) begin
      $display("[FAIL] Expected tx_full = 1 after filling FIFO");
      err_count = err_count + 1;
    end else begin
      $display("[PASS] tx_full asserted properly at capacity");
    end

    for (i = 0; i < (1 << FIFO_AW); i = i + 1) begin
      read_and_check_rx_fifo(8'h10 + i[7:0]);
    end
    read_and_check_rx_fifo(8'hFF);

    wait (!tx_busy && tx_empty);
    repeat (20) @(posedge clk);

    // 4. Test Framing Error Detection (force rx low during stop bit)
    $display("--- Test 3: Framing Error Check ---");
    inject_frame_err = 1'b1;
    repeat (13 * CLKS_PER_BIT) @(posedge clk);
    inject_frame_err = 1'b0;

    if (!rx_empty) begin
      $display("[FAIL] Corrupted frame should NOT have been pushed into RX FIFO");
      err_count = err_count + 1;
    end else begin
      $display("[PASS] Bad stop-bit frame rejected from RX FIFO");
    end

    repeat (20) @(posedge clk);

    // 5. Test Parity Error Detection (flip 1 data bit mid-transfer, keep stop bit valid)
    $display("--- Test 4: Parity Error Check ---");
    write_tx_fifo(8'h3C);
    wait (tx_busy);
    repeat (3 * CLKS_PER_BIT) @(posedge clk); // Wait until inside data bits
    flip_bit = 1'b1;                          // Invert 1 bit on the serial wire
    repeat (CLKS_PER_BIT) @(posedge clk);
    flip_bit = 1'b0;                          // Restore line so parity & stop bits arrive intact

    wait (!tx_busy && tx_empty);
    repeat (20) @(posedge clk);

    if (parity_err_seen !== 1'b1 || !rx_empty) begin
      $display("[FAIL] Parity error was not caught or bad byte entered RX FIFO");
      err_count = err_count + 1;
    end else begin
      $display("[PASS] rx_parity_err asserted and corrupted byte blocked from RX FIFO");
    end

    // Summary
    if (err_count == 0)
      $display("=== ALL TESTS PASSED ===");
    else
      $display("=== TESTS FAILED WITH %0d ERRORS ===", err_count);

    $finish;
  end

  // Watchdog timer
  initial begin
    #(CLK_PERIOD * 60000);
    $display("[TIMEOUT] Simulation hung!");
    $finish;
  end

endmodule