// UART transmitter, 8E1 or 8O1, least significant bit first.
module uart_tx #(
  parameter CLKS_PER_BIT = 16,
  parameter PARITY_ODD   = 1'b0   // 0 = Even parity (8E1), 1 = Odd parity (8O1)
)(
  input  wire       clk, rst,
  input  wire       start,
  input  wire [7:0] data,
  output reg        tx,
  output wire       busy
);
  reg [10:0] shift;    // {stop, parity, data[7:0], start}
  reg [3:0]  bits;     // 11 bits left to send
  reg [15:0] cnt;

  wire parity_bit = (^data) ^ PARITY_ODD;

  assign busy = (bits != 0);

  always @(posedge clk) begin
    if (rst) begin
      tx <= 1'b1; bits <= 0; cnt <= 0; shift <= 11'h7ff;
    end else if (!busy) begin
      tx <= 1'b1;
      if (start) begin
        shift <= {1'b1, parity_bit, data, 1'b0};
        tx    <= 1'b0;
        bits  <= 4'd11;
        cnt   <= 0;
      end
    end else if (cnt == CLKS_PER_BIT-1) begin
      cnt   <= 0;
      bits  <= bits - 1'b1;
      shift <= {1'b1, shift[10:1]};
      tx    <= shift[1];
    end else
      cnt <= cnt + 1'b1;
  end
endmodule