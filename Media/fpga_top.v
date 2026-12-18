// fpga_top.v: the whole design that goes on the Nexys A7
//   tone generators -> FIR filter -> capture 1024 samples -> send to PC over USB
module fpga_top #(
    parameter CLKS_PER_SAMPLE = 100,     // 100 MHz / 100 = 1 MHz sample rate
    parameter CLKS_PER_BIT    = 868,     // 115200 baud
    parameter CAPTURE_LEN     = 1024     // samples per frame sent to the PC
)(
    input  wire        CLK100MHZ,        // board clock
    input  wire        CPU_RESETN,       // red CPU RESET button (0 when pressed)
    input  wire [1:0]  SW,               // SW0 = 150 kHz on/off, SW1 = 400 kHz on/off
    output wire [15:0] LED,
    output wire        UART_RXD_OUT      // to the PC over the USB cable
);
    wire clk = CLK100MHZ;

    // ---------- reset and switches, synchronized to the clock ----------
    // Buttons and switches change at random times; passing them through two
    // flip-flops stops the design from seeing a half-changed value.
    reg [1:0] rst_sync = 2'b11;
    always @(posedge clk) rst_sync <= {rst_sync[0], ~CPU_RESETN};
    wire rst = rst_sync[1];

    reg [1:0] sw_a = 2'b00, sw = 2'b00;
    always @(posedge clk) begin sw_a <= SW; sw <= sw_a; end

    // ---------- 1 MHz sample tick ----------
    reg [$clog2(CLKS_PER_SAMPLE)-1:0] div = 0;
    reg tick = 1'b0, tick_d = 1'b0;
    always @(posedge clk) begin
        tick   <= (div == CLKS_PER_SAMPLE - 1);
        div    <= (div == CLKS_PER_SAMPLE - 1) ? 0 : div + 1'b1;
        tick_d <= tick;                  // one clock later, the new tone samples are ready
    end

    // ---------- two tone generators ----------
    wire signed [15:0] tone_150k, tone_400k;
    dds #(.PHASE_INC(32'd644245094))  gen150 (.clk(clk), .tick(tick), .sample(tone_150k));
    dds #(.PHASE_INC(32'd1717986918)) gen400 (.clk(clk), .tick(tick), .sample(tone_400k));

    wire signed [15:0] x = (sw[0] ? tone_150k : 16'sd0) + (sw[1] ? tone_400k : 16'sd0);

    // ---------- the FIR filter from step 1 ----------
    wire               y_valid;
    wire signed [15:0] y;
    fir_serial filter (
        .clk(clk), .rst(rst),
        .in_valid(tick_d), .in_data(x),
        .out_valid(y_valid), .out_data(y)
    );

    // ---------- capture 1024 (input, output) pairs ----------
    localparam AW    = $clog2(CAPTURE_LEN);
    localparam TOTAL = 2 + 4 * CAPTURE_LEN;     // 2 header bytes + 4 bytes per pair
    localparam BW    = $clog2(TOTAL + 1);

    reg [15:0] xbuf [0:CAPTURE_LEN-1];
    reg [15:0] ybuf [0:CAPTURE_LEN-1];

    localparam CAPTURE = 1'b0, SEND = 1'b1;
    reg state = CAPTURE;
    reg [AW-1:0] wr_idx = 0;
    reg signed [15:0] x_hold = 16'sd0;          // input that matches the next output

    always @(posedge clk) begin
        if (tick_d) x_hold <= x;
        if (state == CAPTURE && y_valid) begin
            xbuf[wr_idx] <= x_hold;
            ybuf[wr_idx] <= y;
        end
    end

    // ---------- send one frame: A5 5A, then x_hi x_lo y_hi y_lo per pair ----------
    reg  [BW-1:0] b = 0;                        // which byte of the frame
    wire [BW-1:0] bm2    = b - 2'd2;
    wire [AW-1:0] rd_idx = bm2[AW+1:2];         // which pair
    wire [1:0]    part   = bm2[1:0];            // which of its 4 bytes

    reg [15:0] x_rd = 0, y_rd = 0;
    always @(posedge clk) begin                 // block-RAM read (1 clock delay)
        x_rd <= xbuf[rd_idx];
        y_rd <= ybuf[rd_idx];
    end

    reg [7:0] tx_byte;
    always @(*) begin
        if      (b == 0)    tx_byte = 8'hA5;
        else if (b == 1)    tx_byte = 8'h5A;
        else case (part)
            2'd0:    tx_byte = x_rd[15:8];
            2'd1:    tx_byte = x_rd[7:0];
            2'd2:    tx_byte = y_rd[15:8];
            default: tx_byte = y_rd[7:0];
        endcase
    end

    reg  tx_start = 1'b0;
    wire tx_busy;
    reg [1:0] step = 0;   // 0: wait for RAM read, 1: start byte, 2: wait busy, 3: wait done

    always @(posedge clk) begin
        tx_start <= 1'b0;
        if (rst) begin
            state  <= CAPTURE;
            wr_idx <= 0;
            b      <= 0;
            step   <= 0;
        end else if (state == CAPTURE) begin
            if (y_valid) begin
                if (wr_idx == CAPTURE_LEN - 1) begin
                    wr_idx <= 0;
                    b      <= 0;
                    step   <= 0;
                    state  <= SEND;
                end else begin
                    wr_idx <= wr_idx + 1'b1;
                end
            end
        end else begin  // SEND
            case (step)
                2'd0: step <= 2'd1;
                2'd1: begin tx_start <= 1'b1; step <= 2'd2; end
                2'd2: if (tx_busy)  step <= 2'd3;
                2'd3: if (!tx_busy) begin
                          if (b == TOTAL - 1) state <= CAPTURE;
                          else                b <= b + 1'b1;
                          step <= 2'd0;
                      end
            endcase
        end
    end

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) uart (
        .clk(clk), .rst(rst), .start(tx_start), .data(tx_byte),
        .tx(UART_RXD_OUT), .busy(tx_busy)
    );

    // ---------- LEDs ----------
    assign LED[1:0]  = sw;          // show which tones are on
    assign LED[14:2] = 13'd0;
    assign LED[15]   = state;       // lit while sending to the PC
endmodule
