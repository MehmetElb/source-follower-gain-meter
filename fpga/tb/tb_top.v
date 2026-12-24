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
// tb_top.v  -  Full system test (top.v)
// ---------------------------------------------------------------------
// Contains a fake MCP3202 that is fed with sine waves like the real card:
//   CH1 (vin) : 1 Vpp  -> ~1241 codes peak-to-peak
//   CH0 (vo)  : vin * Av.  Av = 0.980 (RL=10k, ctrl0=0)
//                          Av = 0.950 (RL=1k,  ctrl0=1)
// These two gains are test values, not measurements of the card.
// The testbench decodes the segment and digit pins to find out what the
// display shows and compares it with the expected value.
// Shorter times for a faster run: 5 ms window, 2 kHz sine, 100 us button.
// (On the real card: 20 ms window, 1 kHz sine, 10 ms button.)
// =====================================================================
`timescale 1 ns / 1 ns
module tb_top;
    reg  clk, btn2_n;
    wire adc_cs_n, adc_sclk, adc_mosi;
    reg  adc_miso;
    wire ctrl0, led3;
    wire seg_a, seg_b, seg_c, seg_d, seg_e, seg_f, seg_g, seg_dp;
    wire dig0, dig1, dig2, dig3;
    integer errors;

    top #(.CLK_DIV(32), .WINDOW_CLKS(250000), .BTN_STABLE(5000), .REFRESH_BITS(8)) dut (
        .clk(clk), .btn2_n(btn2_n),
        .adc_cs_n(adc_cs_n), .adc_sclk(adc_sclk), .adc_mosi(adc_mosi), .adc_miso(adc_miso),
        .ctrl0(ctrl0), .led3(led3),
        .seg_a(seg_a), .seg_b(seg_b), .seg_c(seg_c), .seg_d(seg_d),
        .seg_e(seg_e), .seg_f(seg_f), .seg_g(seg_g), .seg_dp(seg_dp),
        .dig0(dig0), .dig1(dig1), .dig2(dig2), .dig3(dig3));

    initial clk = 1;
    always #10 clk = ~clk;                // 50 MHz

    // ---------------- fake MCP3202 + signals ----------------
    real    vin_amp;                      // CH1 amplitude (codes), 620.5 = 1 Vpp
    real    f_hz;                         // signal frequency
    real    av_true;                    // gain of the simulated circuit
    integer rise_n, value, cmd_ch;
    reg [3:0]  rx_cmd;
    reg [11:0] tx;

    always @(negedge adc_cs_n) begin rise_n = 0; rx_cmd = 0; end
    always @(posedge adc_cs_n) adc_miso <= 1'bz;
    always @(posedge adc_sclk) if (!adc_cs_n) begin
        if (rise_n < 4) rx_cmd = {rx_cmd[2:0], adc_mosi};
        rise_n = rise_n + 1;
    end
    always @(negedge adc_sclk) if (!adc_cs_n) begin
        if (rise_n == 4) begin
            if (rx_cmd[3] !== 1'b1 || rx_cmd[2] !== 1'b1 || rx_cmd[0] !== 1'b1) begin
                $display("** FAILED: wrong command sent to the ADC: %b", rx_cmd); errors = errors + 1;
            end
            cmd_ch = rx_cmd[1];
            // sine value right now; CH0 has ~1.6 V DC (source), CH1 is centred at 1.65 V
            if (cmd_ch == 0)
                value = 1985 + $rtoi(av_true * vin_amp * $sin(6.2831853 * f_hz * $realtime * 1e-9));
            else
                value = 2048 + $rtoi(vin_amp * $sin(6.2831853 * f_hz * $realtime * 1e-9));
            tx = value;
            adc_miso <= #50 1'b0;                     // null bit
        end else if (rise_n >= 5 && rise_n <= 16) begin
            adc_miso <= #50 tx[11];
            tx = {tx[10:0], 1'b0};
        end
    end

    always @(*) av_true = ctrl0 ? 0.950 : 0.980;  // the gain changes with the load

    // ---------------- read the display ----------------
    reg [6:0] seg_n;
    reg [3:0] digit [0:3];                // digits seen on D0..D3
    reg [3:0] dp_seen;                      // which decimal points are on
    function [3:0] decode(input [6:0] s);    // segments -> digit (A = dash, F = unknown)
        case (s)
            7'b0000001: decode = 0;  7'b1001111: decode = 1;  7'b0010010: decode = 2;
            7'b0000110: decode = 3;  7'b1001100: decode = 4;  7'b0100100: decode = 5;
            7'b0100000: decode = 6;  7'b0001111: decode = 7;  7'b0000000: decode = 8;
            7'b0000100: decode = 9;  7'b1111110: decode = 4'hA;
            default:    decode = 4'hF;
        endcase
    endfunction
    always @(negedge clk) begin
        seg_n = {seg_a, seg_b, seg_c, seg_d, seg_e, seg_f, seg_g};
        case ({dig3, dig2, dig1, dig0})
            4'b1110: begin digit[0] = decode(seg_n); dp_seen[3] = ~seg_dp; end
            4'b1101: begin digit[1] = decode(seg_n); dp_seen[2] = ~seg_dp; end
            4'b1011: begin digit[2] = decode(seg_n); dp_seen[1] = ~seg_dp; end
            4'b0111: begin digit[3] = decode(seg_n); dp_seen[0] = ~seg_dp; end
        endcase
    end
    wire [15:0] display_bcd  = {digit[0], digit[1], digit[2], digit[3]};
    wire [13:0] display_num = digit[0]*1000 + digit[1]*100 + digit[2]*10 + digit[3];

    task wait_ms(input integer ms);
        begin repeat (ms) #1000000; end
    endtask

    task press_release;                       // press and release with bounce
        integer k;
        begin
            for (k = 0; k < 5; k = k + 1) begin btn2_n = ~btn2_n; #200; end
            btn2_n = 0; #300000;
            for (k = 0; k < 5; k = k + 1) begin btn2_n = ~btn2_n; #200; end
            btn2_n = 1; #300000;
        end
    endtask

    initial begin
        errors = 0; btn2_n = 1; adc_miso = 1'bz;
        vin_amp = 620.5; f_hz = 2000.0;
        rise_n = 0; rx_cmd = 0; tx = 0; dp_seen = 0;
        digit[0] = 4'hF; digit[1] = 4'hF; digit[2] = 4'hF; digit[3] = 4'hF;

        // --- 1) power-up: RL = 10k, expect Av = 0.980 ---
        wait_ms(100);
        $display("\nDisplay: %h.%h%h%h   (RL=10k)", digit[0], digit[1], digit[2], digit[3]);
        `assert(ctrl0, 1'b0, "ctrl0", "power-up", "RL must be 10k (0) at power-up", "%b")
        `assert(led3, 1'b0, "led3", "power-up", "LED3 must be off", "%b")
        `assert(dp_seen, 4'b1000, "point", "power-up", "point must be on the leftmost digit", "%b")
        `assert((display_num >= 970 && display_num <= 990), 1'b1, "0.970<=Av<=0.990", "Av=0.980", "wrong Av", "%b")

        // --- 2) press BTN2: RL = 1k, expect Av = 0.950 ---
        press_release;
        wait_ms(100);
        $display("\nDisplay: %h.%h%h%h   (RL=1k)", digit[0], digit[1], digit[2], digit[3]);
        `assert(ctrl0, 1'b1, "ctrl0", "press 1", "RL must be 1k (1)", "%b")
        `assert(led3, 1'b1, "led3", "press 1", "LED3 must be on", "%b")
        `assert((display_num >= 940 && display_num <= 960), 1'b1, "0.940<=Av<=0.960", "Av=0.950", "wrong Av", "%b")

        // --- 3) press again: back to 10k ---
        press_release;
        wait_ms(20);
        `assert(ctrl0, 1'b0, "ctrl0", "press 2", "must return to 10k (0)", "%b")

        // --- 4) no input signal: expect "----" ---
        vin_amp = 0.0;
        wait_ms(100);
        $display("\nDisplay: %h%h%h%h   (no signal)", digit[0], digit[1], digit[2], digit[3]);
        `assert(display_bcd, 16'hAAAA, "display", "vin=0", "must show ---- without a signal", "%h")

        if (errors == 0) $display("\n===== ALL TESTS PASSED =====");
        else             $display("\n===== %0d TEST(S) FAILED =====", errors);
        $finish;
    end
endmodule
