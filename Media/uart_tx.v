// uart_tx.v: sends one byte over a serial line (8 data bits, no parity, 1 stop bit)
// The line sits at 1 when idle. A byte is: start bit (0), 8 data bits
// (lowest bit first), stop bit (1). Each bit lasts CLKS_PER_BIT clocks.
// 100 MHz / 115200 baud = 868 clocks per bit.
module uart_tx #(
    parameter CLKS_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       start,      // 1-clock pulse: send 'data'
    input  wire [7:0] data,
    output reg        tx = 1'b1,  // the serial line
    output wire       busy        // 1 while a byte is being sent
);
    reg [9:0] frame;              // {stop bit, data, start bit}
    reg [3:0] bit_idx;            // which of the 10 bits is on the line
    reg [$clog2(CLKS_PER_BIT)-1:0] clk_cnt;
    reg active = 1'b0;
    assign busy = active;

    always @(posedge clk) begin
        if (rst) begin
            active <= 1'b0;
            tx     <= 1'b1;
        end else if (!active) begin
            if (start) begin
                frame   <= {1'b1, data, 1'b0};
                bit_idx <= 4'd0;
                clk_cnt <= 0;
                tx      <= 1'b0;              // start bit goes out now
                active  <= 1'b1;
            end
        end else if (clk_cnt == CLKS_PER_BIT - 1) begin
            clk_cnt <= 0;
            if (bit_idx == 4'd9) begin        // stop bit finished
                active <= 1'b0;
                tx     <= 1'b1;
            end else begin
                bit_idx <= bit_idx + 1'b1;
                tx      <= frame[bit_idx + 1];
            end
        end else begin
            clk_cnt <= clk_cnt + 1'b1;
        end
    end
endmodule
