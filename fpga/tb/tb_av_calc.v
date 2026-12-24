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
// tb_av_calc.v  -  Gain (division) test
// ---------------------------------------------------------------------
//   av_x1000 = pp_out * 1000 / pp_in   (rounded down)
// =====================================================================
`timescale 1 ns / 1 ns
module tb_av_calc;
    reg         clk, rst, start;
    reg  [11:0] pp_out, pp_in;
    wire [13:0] av_x1000;
    wire        valid, done;
    integer     errors;

    av_calc dut (.clk(clk), .rst(rst), .start(start), .pp_out(pp_out),
                 .pp_in(pp_in), .av_x1000(av_x1000), .valid(valid), .done(done));

    initial clk = 1;
    always #10 clk = ~clk;

    task calculate(input [11:0] o, input [11:0] g);
        begin
            @(negedge clk) pp_out = o; pp_in = g; start = 1;
            @(negedge clk) start = 0;
            @(posedge done); @(negedge clk);
        end
    endtask

    initial begin
        errors = 0;
        rst = 1; start = 0; pp_out = 0; pp_in = 0;
        #50 rst = 0;

        calculate(1180, 1241);   // ~0.95  (1 Vpp input, Av = 0.95)
        `assert(av_x1000, 14'd950, "av_x1000", "1180/1241", "must be 0.950", "%0d")
        `assert(valid, 1'b1, "valid", "pp_in=1241", "must be valid", "%b")

        calculate(1000, 1000);
        `assert(av_x1000, 14'd1000, "av_x1000", "1000/1000", "must be 1.000", "%0d")

        calculate(500, 1000);
        `assert(av_x1000, 14'd500, "av_x1000", "500/1000", "must be 0.500", "%0d")

        calculate(1, 3);
        `assert(av_x1000, 14'd333, "av_x1000", "1/3", "must be 333", "%0d")

        calculate(4095, 100);    // 40.95 -> does not fit on the display
        `assert(av_x1000, 14'd9999, "av_x1000", "4095/100", "must saturate at 9999", "%0d")

        calculate(800, 10);      // input too small -> no signal
        `assert(valid, 1'b0, "valid", "pp_in=10", "must be invalid", "%b")

        calculate(800, 0);       // division by zero
        `assert(valid, 1'b0, "valid", "pp_in=0", "division by zero must be invalid", "%b")

        if (errors == 0) $display("\n===== ALL TESTS PASSED =====");
        else             $display("\n===== %0d TEST(S) FAILED =====", errors);
        $finish;
    end
endmodule
