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
// tb_display_mux.v  -  Display scanning test
// ---------------------------------------------------------------------
//   REFRESH_BITS = 4 for a faster run (each digit is on for 4 clk).
//   "0.950" is displayed and every digit is checked in turn:
//     - is only one digit selected (a single 0 in dig_n)
//     - is the right number shown on that digit
//     - is the decimal point on D0 only
// =====================================================================
`timescale 1 ns / 1 ns
module tb_display_mux;
    reg         clk, rst;
    reg  [15:0] digits;
    reg  [3:0]  dp_on;
    wire [6:0]  seg_n;
    wire        dp_n;
    wire [3:0]  dig_n;
    integer     errors;

    display_mux #(.REFRESH_BITS(4)) dut (.clk(clk), .rst(rst), .digits(digits),
        .dp_on(dp_on), .seg_n(seg_n), .dp_n(dp_n), .dig_n(dig_n));

    initial clk = 1;
    always #10 clk = ~clk;

    initial begin
        errors = 0;
        rst = 1; digits = 16'h0950; dp_on = 4'b1000;
        #45 rst = 0;                       // counter 0: D0 selected
        #20
        `assert(dig_n, 4'b1110, "dig_n", "sel=0", "D0 must be selected", "%b")
        `assert(seg_n, 7'b0000001, "seg_n", "D0", "D0 must show 0", "%b")
        `assert(dp_n, 1'b0, "dp_n", "D0", "point must be on at D0", "%b")
        #80
        `assert(dig_n, 4'b1101, "dig_n", "sel=1", "D1 must be selected", "%b")
        `assert(seg_n, 7'b0000100, "seg_n", "D1", "D1 must show 9", "%b")
        `assert(dp_n, 1'b1, "dp_n", "D1", "point must be off at D1", "%b")
        #80
        `assert(dig_n, 4'b1011, "dig_n", "sel=2", "D2 must be selected", "%b")
        `assert(seg_n, 7'b0100100, "seg_n", "D2", "D2 must show 5", "%b")
        #80
        `assert(dig_n, 4'b0111, "dig_n", "sel=3", "D3 must be selected", "%b")
        `assert(seg_n, 7'b0000001, "seg_n", "D3", "D3 must show 0", "%b")
        #80
        `assert(dig_n, 4'b1110, "dig_n", "scan done", "must return to D0", "%b")

        digits = 16'hAAAA; dp_on = 4'b0000; #1
        `assert(seg_n, 7'b1111110, "seg_n", "code A", "must be a dash (-)", "%b")

        if (errors == 0) $display("\n===== ALL TESTS PASSED =====");
        else             $display("\n===== %0d TEST(S) FAILED =====", errors);
        $finish;
    end
endmodule
