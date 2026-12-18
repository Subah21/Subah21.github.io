// fir_serial.v
// 63-tap FIR filter using ONE multiplier, reused 63 times per sample.
// Inputs and outputs are 16-bit signed Q1.15 numbers.
module fir_serial #(
    parameter N         = 63,               // number of taps
    parameter COEF_FILE = "fir_coefs.mem"   // weights made by make_fir_files.py
)(
    input  wire               clk,          // 100 MHz clock
    input  wire               rst,          // synchronous reset, active high
    input  wire               in_valid,     // 1-clock pulse: new sample on in_data
    input  wire signed [15:0] in_data,      // input sample
    output reg                out_valid,    // 1-clock pulse: result on out_data
    output reg  signed [15:0] out_data      // filtered sample
);

    // ---------------- storage ----------------
    reg signed [15:0] coefs   [0:N-1];      // the 63 weights (read-only)
    reg signed [15:0] samples [0:N-1];      // the last 63 input samples

    integer i;
    initial begin
        $readmemh(COEF_FILE, coefs);
        for (i = 0; i < N; i = i + 1)
            samples[i] = 16'sd0;            // start with an empty history
    end

    // ---------------- control registers ----------------
    localparam AW = $clog2(N);              // bits needed to count to N (6)
    reg [AW-1:0] wr_ptr;                    // where the next sample is written
    reg [AW-1:0] rd_ptr;                    // which sample is being multiplied
    reg [AW-1:0] k;                         // which weight is being used
    reg          busy;                      // 1 while doing the 63 multiplies
    reg          done;                      // 1 for one clock after the last multiply
    reg signed [37:0] acc;                  // running sum (38 bits so it can't overflow)

    // ---------------- the math ----------------
    wire signed [31:0] product = samples[rd_ptr] * coefs[k];
    wire signed [37:0] rounded = acc + 38'sd16384;      // add half before shifting = rounding
    wire signed [22:0] shifted = rounded >>> 15;        // back to the Q1.15 scale
    wire signed [15:0] clipped = (shifted >  23'sd32767) ?  16'sd32767 :
                                 (shifted < -23'sd32768) ? -16'sd32768 :
                                  shifted[15:0];

    // ---------------- the state machine ----------------
    always @(posedge clk) begin
        out_valid <= 1'b0;                  // default: no output this clock
        done      <= 1'b0;

        if (rst) begin
            wr_ptr   <= 0;
            rd_ptr   <= 0;
            k        <= 0;
            busy     <= 1'b0;
            acc      <= 38'sd0;
            out_data <= 16'sd0;
        end else begin
            // 1) A new sample arrives: store it and start the multiplies
            if (in_valid && !busy) begin
                samples[wr_ptr] <= in_data;
                rd_ptr <= wr_ptr;                               // begin at the newest sample
                wr_ptr <= (wr_ptr == N-1) ? 0 : wr_ptr + 1;     // circular buffer
                k      <= 0;
                acc    <= 38'sd0;
                busy   <= 1'b1;
            end
            // 2) One multiply-accumulate per clock, newest sample first
            else if (busy) begin
                acc    <= acc + product;
                rd_ptr <= (rd_ptr == 0) ? N-1 : rd_ptr - 1;     // step back in time
                if (k == N-1) begin
                    busy <= 1'b0;
                    done <= 1'b1;
                end else begin
                    k <= k + 1;
                end
            end

            // 3) The clock after the last multiply: round, clip, output
            if (done) begin
                out_data  <= clipped;
                out_valid <= 1'b1;
            end
        end
    end

endmodule
