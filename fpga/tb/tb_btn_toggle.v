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
// tb_btn_toggle.v  -  Button test
// ---------------------------------------------------------------------
//   STABLE_CLKS = 50 (1 us) for a faster run (10 ms on the card).
//   1) press with bounce    -> ctrl must change exactly once
//   2) release              -> ctrl must not change
//   3) short glitch (noise) -> ctrl must not change
//   4) second press         -> ctrl must return to 0
// =====================================================================
`timescale 1 ns / 1 ns
module tb_btn_toggle;
    reg  clk, rst, btn_n;
    wire ctrl;
    integer errors, k;

    btn_toggle #(.STABLE_CLKS(50)) dut (.clk(clk), .rst(rst), .btn_n(btn_n), .ctrl(ctrl));

    initial clk = 1;
    always #10 clk = ~clk;

    task bounce_then_hold(input final_value);   // bounce 6 times, then stay at final_value
        begin
            for (k = 0; k < 6; k = k + 1) begin
                btn_n = ~btn_n; #150;
            end
            btn_n = final_value; #3000;
        end
    endtask

    initial begin
        errors = 0;
        rst = 1; btn_n = 1;               // not pressed
        #100 rst = 0; #500;
        `assert(ctrl, 1'b0, "ctrl", "start", "must be 0 (10k) at power-up", "%b")

        bounce_then_hold(0);                 // press
        `assert(ctrl, 1'b1, "ctrl", "press 1", "must be 1 (1k)", "%b")

        bounce_then_hold(1);                 // release
        `assert(ctrl, 1'b1, "ctrl", "release", "must not change on release", "%b")

        btn_n = 0; #300; btn_n = 1; #3000; // 300 ns glitch (shorter than 1 us)
        `assert(ctrl, 1'b1, "ctrl", "short glitch", "glitch must be ignored", "%b")

        bounce_then_hold(0);                 // press again
        `assert(ctrl, 1'b0, "ctrl", "press 2", "must return to 0 (10k)", "%b")

        if (errors == 0) $display("\n===== ALL TESTS PASSED =====");
        else             $display("\n===== %0d TEST(S) FAILED =====", errors);
        $finish;
    end
endmodule
