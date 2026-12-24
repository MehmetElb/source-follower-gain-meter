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
// tb_peak_detect.v  -  Peak-to-peak detector test
// ---------------------------------------------------------------------
//   Window 1: 100, 900, 400, 50, 700  -> max 900, min 50 -> pp = 850
//   Window 2: always 2000             -> pp = 0
//   Window 3: no samples              -> pp = 0
//   Window 4: 0 and 4095              -> pp = 4095
// =====================================================================
`timescale 1 ns / 1 ns
module tb_peak_detect;
    reg         clk, rst, sample_valid, window_end;
    reg  [11:0] sample;
    wire [11:0] pp;
    wire        pp_valid;
    integer     errors;

    peak_detect dut (.clk(clk), .rst(rst), .sample_valid(sample_valid),
                     .sample(sample), .window_end(window_end),
                     .pp(pp), .pp_valid(pp_valid));

    initial clk = 1;
    always #10 clk = ~clk;

    task put_sample(input [11:0] v);          // apply a sample for 1 clk
        begin
            @(negedge clk) sample = v; sample_valid = 1;
            @(negedge clk) sample_valid = 0;
        end
    endtask

    task end_window;                  // window_end for 1 clk
        begin
            @(negedge clk) window_end = 1;
            @(negedge clk) window_end = 0;
        end
    endtask

    initial begin
        errors = 0;
        rst = 1; sample_valid = 0; window_end = 0; sample = 0;
        #50 rst = 0;

        put_sample(100); put_sample(900); put_sample(400); put_sample(50); put_sample(700);
        end_window;
        `assert(pp, 12'd850, "pp", "100,900,400,50,700", "wrong peak-to-peak", "%0d")

        put_sample(2000); put_sample(2000); put_sample(2000);
        end_window;
        `assert(pp, 12'd0, "pp", "always 2000", "pp must be 0 for a constant signal", "%0d")

        end_window;
        `assert(pp, 12'd0, "pp", "no samples", "pp must be 0 without samples", "%0d")

        put_sample(0); put_sample(4095);
        end_window;
        `assert(pp, 12'd4095, "pp", "0 and 4095", "full scale wrong", "%0d")

        if (errors == 0) $display("\n===== ALL TESTS PASSED =====");
        else             $display("\n===== %0d TEST(S) FAILED =====", errors);
        $finish;
    end
endmodule
