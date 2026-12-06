// UART receiver, 8E1 or 8O1. Samples each bit in the middle.
module uart_rx #(
  parameter CLKS_PER_BIT = 16,
  parameter PARITY_ODD   = 1'b0   // Must match transmitter's PARITY_ODD
)(
  input  wire       clk, rst,
  input  wire       rx,
  output reg  [7:0] data,
  output reg        valid,        // one-cycle pulse, good frame
  output reg        parity_err,   // one-cycle pulse, parity mismatch
  output reg        frame_err     // one-cycle pulse, stop bit was 0
);
  localparam IDLE = 3'd0, START = 3'd1, DATA = 3'd2, PARITY = 3'd3, STOP = 3'd4;

  reg [1:0]  sync;
  reg [2:0]  state;
  reg [15:0] cnt;
  reg [2:0]  idx;
  reg [7:0]  sh;
  reg        p_ok;
  wire       rxs = sync[1];

  always @(posedge clk) begin
    sync       <= {sync[0], rx};
    valid      <= 1'b0;
    parity_err <= 1'b0;
    frame_err  <= 1'b0;

    if (rst) begin
      sync <= 2'b11; state <= IDLE; cnt <= 0; idx <= 0;
      data <= 0; sh <= 0; p_ok <= 1'b0;
    end else case (state)
      IDLE: begin
        cnt <= 0;
        if (!rxs) state <= START;
      end

      START: if (cnt == CLKS_PER_BIT/2 - 1) begin
        cnt   <= 0;
        idx   <= 0;
        state <= rxs ? IDLE : DATA;
      end else cnt <= cnt + 1'b1;

      DATA: if (cnt == CLKS_PER_BIT-1) begin
        cnt <= 0;
        sh  <= {rxs, sh[7:1]};
        idx <= idx + 1'b1;
        if (idx == 3'd7) state <= PARITY;
      end else cnt <= cnt + 1'b1;

      PARITY: if (cnt == CLKS_PER_BIT-1) begin
        cnt   <= 0;
        p_ok  <= (rxs == ((^sh) ^ PARITY_ODD));
        state <= STOP;
      end else cnt <= cnt + 1'b1;

      STOP: if (cnt == CLKS_PER_BIT-1) begin
        cnt   <= 0;
        state <= IDLE;
        if (!rxs)
          frame_err <= 1'b1;
        else if (!p_ok)
          parity_err <= 1'b1;
        else begin
          data  <= sh;
          valid <= 1'b1;
        end
      end else cnt <= cnt + 1'b1;
    endcase
  end
endmodule