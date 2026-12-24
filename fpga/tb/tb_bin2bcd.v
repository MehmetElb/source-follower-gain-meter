`define assert(actual, expected, outputName, inputs, description, type) \
    $write("\nTIME: "); $write($realtime); \
    if (actual == expected) \
        $display("   PASSED:   "); \
    else begin \
        $display(" ** FAILED:   "); \
        errors = errors + 1; \
        if (description) $display("TEST: %s", description); \
    end \
    $write("%s = ", outputName, type, actual); \
    $write(", EXPECTED: ", type, expected); \
    if (inputs) $display(" WITH: %s", inputs);
// End of `assert macro.

// ModelSim asks "Are you sure you want to finish?" at $finish: answer No.

// =====================================================================
// tb_bin2bcd.v  -  Double dabble test
// ---------------------------------------------------------------------
//   1) a few values are checked one by one
//   2) ALL numbers from 0 to 9999 are tried
// =====================================================================
`timescale 1 ns / 1 ns
module tb_bin2bcd;
    reg  [13:0] bin;
    wire [15:0] bcd;
    integer     errors, n, wrong;
    reg  [15:0] expected_bcd;

    bin2bcd dut (.bin(bin), .bcd(bcd));

    initial begin
        errors = 0;
        bin = 0;    #10 `assert(bcd, 16'h0000, "bcd", "bin=0",    "0 wrong",    "%h")
        bin = 950;  #10 `assert(bcd, 16'h0950, "bcd", "bin=950",  "950 wrong",  "%h")
        bin = 1000; #10 `assert(bcd, 16'h1000, "bcd", "bin=1000", "1000 wrong", "%h")
        bin = 4095; #10 `assert(bcd, 16'h4095, "bcd", "bin=4095", "4095 wrong", "%h")
        bin = 9999; #10 `assert(bcd, 16'h9999, "bcd", "bin=9999", "9999 wrong", "%h")

        // try all of them
        wrong = 0;
        for (n = 0; n <= 9999; n = n + 1) begin
            bin = n; #1;
            expected_bcd = ((n/1000) << 12) | (((n/100)%10) << 8) | (((n/10)%10) << 4) | (n%10);
            if (bcd !== expected_bcd) wrong = wrong + 1;
        end
        `assert(wrong, 0, "wrong count", "all of 0..9999", "some numbers are wrong", "%0d")

        if (errors == 0) $display("\n===== ALL TESTS PASSED =====");
        else             $display("\n===== %0d TEST(S) FAILED =====", errors);
        $finish;
    end
endmodule
