// =====================================================================
// top.v  -  Top module of the BSS138 source follower card for TriPi
// ---------------------------------------------------------------------
// Data flow:
//   1) mcp3202_spi : reads CH0 (vo) and CH1 (vin) from the ADC in turn
//   2) peak_detect : peak-to-peak value of each channel over 20 ms
//   3) av_calc     : Av = pp(CH0) / pp(CH1), multiplied by 1000
//   4) average of 8 results (stops the display flickering, ~160 ms)
//   5) bin2bcd     : splits the number into 4 decimal digits
//   6) display_mux : shows it as "0.950"
//   7) btn_toggle  : every BTN2 press toggles CTRL0 (RL 10k <-> 1k)
//      LED3 on = the 1 kOhm load is selected
// Shows "----" when there is no input signal.
// =====================================================================
module top #(
    parameter CLK_DIV      = 32,         // SCLK = 781 kHz
    parameter WINDOW_CLKS  = 1000000,    // 20 ms window
    parameter BTN_STABLE   = 500000,     // 10 ms debounce time
    parameter REFRESH_BITS = 18          // display scan rate
)(
    input  wire clk,                     // 50 MHz (package pin 75)
    input  wire btn2_n,                  // BTN2, 0 = pressed
    // ADC (MCP3202)
    output wire adc_cs_n,
    output wire adc_sclk,
    output wire adc_mosi,
    input  wire adc_miso,
    // load select and status LED
    output wire ctrl0,                   // 1 = RL ~1 kOhm, 0 = RL 10 kOhm
    output wire led3,                    // same as ctrl0
    // 7 segments: 0 = on
    output wire seg_a, seg_b, seg_c, seg_d, seg_e, seg_f, seg_g, seg_dp,
    // digit select: 0 = on.  dig0 leftmost, dig3 rightmost
    output wire dig0, dig1, dig2, dig3
);
    // -----------------------------------------------------------------
    // Power-on reset: rst = 1 for the first 128 clk
    // (flip-flops power up as 0; the initial block is for the simulator)
    // -----------------------------------------------------------------
    reg [7:0] por_cnt;
    initial por_cnt = 8'd0;
    wire rst = ~por_cnt[7];
    always @(posedge clk) begin
        if (!por_cnt[7]) por_cnt <= por_cnt + 8'd1;
    end

    // -----------------------------------------------------------------
    // 1) ADC readout: continuous, channel alternates after each sample
    // -----------------------------------------------------------------
    reg         ch_sel;                  // channel of the next conversion
    wire [11:0] adc_data;
    wire        adc_ch;
    wire        adc_done;

    mcp3202_spi #(.CLK_DIV(CLK_DIV)) u_spi (
        .clk(clk), .rst(rst),
        .start(1'b1),                    // always converting
        .ch(ch_sel),
        .cs_n(adc_cs_n), .sclk(adc_sclk), .mosi(adc_mosi), .miso(adc_miso),
        .data(adc_data), .data_ch(adc_ch), .done(adc_done)
    );

    always @(posedge clk) begin
        if (rst)           ch_sel <= 1'b0;
        else if (adc_done) ch_sel <= ~ch_sel;   // CH0, CH1, CH0, CH1 ...
    end

    // -----------------------------------------------------------------
    // 2) 20 ms window counter and two peak-to-peak detectors
    // -----------------------------------------------------------------
    reg  [19:0] win_cnt;
    wire        window_end = (win_cnt == WINDOW_CLKS - 1);

    always @(posedge clk) begin
        if (rst || window_end) win_cnt <= 20'd0;
        else                   win_cnt <= win_cnt + 20'd1;
    end

    wire [11:0] pp0, pp1;                // peak-to-peak of CH0 (vo) and CH1 (vin)
    wire        pp0_valid, pp1_valid;

    peak_detect u_pk0 (
        .clk(clk), .rst(rst),
        .sample_valid(adc_done & (adc_ch == 1'b0)), .sample(adc_data),
        .window_end(window_end), .pp(pp0), .pp_valid(pp0_valid)
    );
    peak_detect u_pk1 (
        .clk(clk), .rst(rst),
        .sample_valid(adc_done & (adc_ch == 1'b1)), .sample(adc_data),
        .window_end(window_end), .pp(pp1), .pp_valid(pp1_valid)
    );

    // -----------------------------------------------------------------
    // 3) Av = pp0 / pp1  (x1000)
    // -----------------------------------------------------------------
    wire [13:0] av_x1000;
    wire        av_valid, av_done;

    av_calc u_av (
        .clk(clk), .rst(rst), .start(pp0_valid),
        .pp_out(pp0), .pp_in(pp1),
        .av_x1000(av_x1000), .valid(av_valid), .done(av_done)
    );

    // -----------------------------------------------------------------
    // 4) average of 8 results -> value to display
    // -----------------------------------------------------------------
    reg  [16:0] av_sum;                  // 8 x 9999 = 79992 fits
    reg  [2:0]  avg_cnt;                 // 0..7
    reg         all_ok;                  // are all 8 results valid
    reg  [13:0] disp_val;
    reg         disp_ok;
    wire [16:0] sum_all = av_sum + av_x1000;

    always @(posedge clk) begin
        if (rst) begin
            av_sum <= 17'd0; avg_cnt <= 3'd0; all_ok <= 1'b1;
            disp_val <= 14'd0; disp_ok <= 1'b0;
        end else if (av_done) begin
            if (avg_cnt == 3'd7) begin
                disp_val <= sum_all[16:3];        // divide by 8 = shift right by 3
                disp_ok  <= all_ok & av_valid;
                av_sum   <= 17'd0;
                all_ok   <= 1'b1;
            end else begin
                av_sum   <= sum_all;
                all_ok   <= all_ok & av_valid;
            end
            avg_cnt <= avg_cnt + 3'd1;            // wraps to 0 after 7
        end
    end

    // -----------------------------------------------------------------
    // 5) + 6) convert to BCD and display
    // -----------------------------------------------------------------
    wire [15:0] bcd;
    bin2bcd u_bcd (.bin(disp_val), .bcd(bcd));

    wire [15:0] digits = disp_ok ? bcd : 16'hAAAA;  // "----" if not valid
    wire [3:0]  dp_on  = disp_ok ? 4'b1000 : 4'b0000; // decimal point on the leftmost digit

    wire [6:0] seg_n;
    wire       dp_n;
    wire [3:0] dig_n;

    display_mux #(.REFRESH_BITS(REFRESH_BITS)) u_disp (
        .clk(clk), .rst(rst), .digits(digits), .dp_on(dp_on),
        .seg_n(seg_n), .dp_n(dp_n), .dig_n(dig_n)
    );

    assign {seg_a, seg_b, seg_c, seg_d, seg_e, seg_f, seg_g} = seg_n;
    assign seg_dp = dp_n;
    assign dig0 = dig_n[0];
    assign dig1 = dig_n[1];
    assign dig2 = dig_n[2];
    assign dig3 = dig_n[3];

    // -----------------------------------------------------------------
    // 7) BTN2 -> CTRL0 (load select), LED3 shows the state
    // -----------------------------------------------------------------
    btn_toggle #(.STABLE_CLKS(BTN_STABLE)) u_btn (
        .clk(clk), .rst(rst), .btn_n(btn2_n), .ctrl(ctrl0)
    );
    assign led3 = ctrl0;
endmodule
