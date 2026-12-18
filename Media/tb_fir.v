// tb_fir.v  (simulation only: never goes on the board)
// Feeds the test signal into fir_serial, checks every output against the
// Python answer key, and saves the outputs to output.txt for plotting.
`timescale 1ns / 1ps

module tb_fir;

    localparam NUM_SAMPLES = 1000;

    // ---------------- fake clock and inputs ----------------
    reg clk = 1'b0;
    always #5 clk = ~clk;                   // flips every 5 ns -> 10 ns period = 100 MHz

    reg               rst      = 1'b1;
    reg               in_valid = 1'b0;
    reg  signed [15:0] in_data = 16'sd0;
    wire              out_valid;
    wire signed [15:0] out_data;

    // ---------------- the design being tested ----------------
    fir_serial dut (
        .clk(clk), .rst(rst),
        .in_valid(in_valid), .in_data(in_data),
        .out_valid(out_valid), .out_data(out_data)
    );

    // ---------------- test data from Python ----------------
    reg [15:0] x_mem [0:NUM_SAMPLES-1];     // test input
    reg [15:0] y_exp [0:NUM_SAMPLES-1];     // correct answers

    integer i;
    integer n_out  = 0;                     // outputs received so far
    integer errors = 0;
    integer fout;

    // ---------------- check every output ----------------
    always @(posedge clk) begin
        if (out_valid) begin
            $fdisplay(fout, "%0d", out_data);
            if (out_data !== $signed(y_exp[n_out])) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("MISMATCH at sample %0d: got %0d, expected %0d",
                             n_out, out_data, $signed(y_exp[n_out]));
            end
            n_out = n_out + 1;
        end
    end

    // ---------------- the test sequence ----------------
    initial begin
        $readmemh("input.mem", x_mem);
        $readmemh("expected.mem", y_exp);
        fout = $fopen("output.txt", "w");

        repeat (5) @(posedge clk);          // hold reset for 5 clocks
        rst <= 1'b0;

        for (i = 0; i < NUM_SAMPLES; i = i + 1) begin
            @(posedge clk);
            in_data  <= x_mem[i];
            in_valid <= 1'b1;               // pulse for exactly one clock
            @(posedge clk);
            in_valid <= 1'b0;
            repeat (98) @(posedge clk);     // one sample every 100 clocks = 1 MHz
        end

        repeat (200) @(posedge clk);        // let the last output come out
        $fclose(fout);

        if (errors == 0 && n_out == NUM_SAMPLES)
            $display("PASS: all %0d outputs match the Python model exactly", n_out);
        else
            $display("FAIL: %0d mismatches, %0d of %0d outputs received",
                     errors, n_out, NUM_SAMPLES);
        $finish;
    end

endmodule
