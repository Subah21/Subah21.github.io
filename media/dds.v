// dds.v: tone generator (Direct Digital Synthesis)
// Every sample tick, a 32-bit "phase" counter moves forward by PHASE_INC.
// The top 10 bits of the phase pick one of 1024 points of a stored sine wave.
// Bigger PHASE_INC = faster trip around the circle = higher frequency:
//     frequency = PHASE_INC / 2^32 * sample_rate
module dds #(
    parameter [31:0] PHASE_INC = 32'd644245094,   // 150 kHz at 1 MHz sample rate
    parameter        LUT_FILE  = "sine_lut.mem"
)(
    input  wire               clk,
    input  wire               tick,                  // 1-clock pulse, once per sample
    output reg  signed [15:0] sample = 16'sd0
);
    reg signed [15:0] lut [0:1023];
    initial $readmemh(LUT_FILE, lut);

    reg [31:0] phase = 32'd0;

    always @(posedge clk) begin
        if (tick) begin
            phase  <= phase + PHASE_INC;              // wraps around by itself at 2^32
            sample <= lut[phase[31:22]];              // top 10 bits = table address
        end
    end
endmodule
