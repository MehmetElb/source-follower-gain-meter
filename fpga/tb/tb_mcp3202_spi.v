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
// tb_mcp3202_spi.v  -  Self-checking testbench for the SPI master
// ---------------------------------------------------------------------
// Contains a fake MCP3202 that behaves as described in the datasheet:
//   - a new conversion starts when CS goes low
//   - reads 4 command bits from MOSI on the rising edges of SCLK
//   - then sends a null bit and B11..B0 on the falling edges
// Checks:
//   * value read by the FPGA = value sent by the fake ADC
//   * data_ch
//   * command bits: Start=1, SGL=1, ODD=channel, MSBF=1
//   * SCLK frequency <= 0.9 MHz (period >= 1111 ns)
//   * CS stays high for at least 500 ns between conversions
// =====================================================================
`timescale 1 ns / 1 ns
module tb_mcp3202_spi;
    reg         clk, rst, start, ch;
    wire        cs_n, sclk, mosi;
    reg         miso;
    wire [11:0] data;
    wire        data_ch, done;
    integer     errors;

    mcp3202_spi #(.CLK_DIV(32)) dut (
        .clk(clk), .rst(rst), .start(start), .ch(ch),
        .cs_n(cs_n), .sclk(sclk), .mosi(mosi), .miso(miso),
        .data(data), .data_ch(data_ch), .done(done)
    );

    // 50 MHz clock: 20 ns period
    initial clk = 1;
    always #10 clk = ~clk;

    // ---------------- fake MCP3202 ----------------
    reg  [11:0] adc_val0, adc_val1;      // values "present" on CH0 and CH1
    integer     rise_n;                  // number of rising edges
    reg  [3:0]  rx_cmd;                  // command bits from the FPGA
    reg  [11:0] tx;                      // value to send
    realtime    t_rise, sclk_period, min_period;
    realtime    t_cs_up, cs_high_time, min_cs_high;

    initial begin
        miso = 1'bz; rise_n = 0; rx_cmd = 0; tx = 0;
        t_rise = 0; min_period = 1e9; t_cs_up = -1; min_cs_high = 1e9;
    end

    always @(negedge cs_n) begin
        rise_n = 0; rx_cmd = 0;
        if (t_cs_up >= 0) begin
            cs_high_time = $realtime - t_cs_up;
            if (cs_high_time < min_cs_high) min_cs_high = cs_high_time;
        end
    end
    always @(posedge cs_n) begin
        miso <= 1'bz;
        if (!rst) t_cs_up = $realtime;   // ignore the high level during reset
    end

    always @(posedge sclk) if (!cs_n) begin
        if (rise_n > 0) begin
            sclk_period = $realtime - t_rise;
            if (sclk_period < min_period) min_period = sclk_period;
        end
        t_rise = $realtime;
        if (rise_n < 4) rx_cmd = {rx_cmd[2:0], mosi};
        rise_n = rise_n + 1;
    end

    always @(negedge sclk) if (!cs_n) begin
        if (rise_n == 4) begin                       // command complete
            tx = rx_cmd[1] ? adc_val1 : adc_val0;    // ODD bit selects the channel
            miso <= #50 1'b0;                        // null bit
        end else if (rise_n >= 5 && rise_n <= 16) begin
            miso <= #50 tx[11];                      // MSB first
            tx = {tx[10:0], 1'b0};
        end
    end

    // ---------------- take one conversion ----------------
    task convert(input channel);
        begin
            @(negedge clk);
            ch = channel; start = 1;
            wait (cs_n == 1'b0);         // hold start=1 until the SPI master begins
            @(negedge clk);
            start = 0;
            @(posedge done);
            @(negedge clk);
        end
    endtask

    initial begin
        errors = 0;
        rst = 1; start = 0; ch = 0;
        adc_val0 = 0; adc_val1 = 0;
        #100 rst = 0;

        // test 1: CH0 = 0xA5A
        adc_val0 = 12'hA5A; adc_val1 = 12'h123;
        convert(0);
        `assert(data, 12'hA5A, "data", "ch=0 adc0=A5A", "CH0 read error", "%h")
        `assert(data_ch, 1'b0, "data_ch", "ch=0", "wrong channel flag", "%b")
        `assert(rx_cmd, 4'b1101, "command", "ch=0", "Start,SGL,ODD,MSBF must be 1,1,0,1", "%b")

        // test 2: CH1 = 0x5A5
        adc_val0 = 12'hFFF; adc_val1 = 12'h5A5;
        convert(1);
        `assert(data, 12'h5A5, "data", "ch=1 adc1=5A5", "CH1 read error", "%h")
        `assert(data_ch, 1'b1, "data_ch", "ch=1", "wrong channel flag", "%b")
        `assert(rx_cmd, 4'b1111, "command", "ch=1", "Start,SGL,ODD,MSBF must be 1,1,1,1", "%b")

        // test 3: extreme values
        adc_val0 = 12'h000; convert(0);
        `assert(data, 12'h000, "data", "adc0=000", "0 not read", "%h")
        adc_val1 = 12'hFFF; convert(1);
        `assert(data, 12'hFFF, "data", "adc1=FFF", "4095 not read", "%h")

        // test 4: both channels back to back
        adc_val0 = 12'd1234; adc_val1 = 12'd2345;
        convert(0);
        `assert(data, 12'd1234, "data", "adc0=1234", "CH0 mixed up", "%d")
        convert(1);
        `assert(data, 12'd2345, "data", "adc1=2345", "CH1 mixed up", "%d")

        // test 5: timing
        `assert((min_period >= 1111.0), 1'b1, "SCLK<=0.9MHz", "CLK_DIV=32", "SCLK too fast", "%b")
        $display("\n   shortest SCLK period  = %0t ns  (%0.1f kHz)", min_period, 1e6/min_period);
        `assert((min_cs_high >= 500.0), 1'b1, "CS high>=500ns", "", "CS high time too short", "%b")
        $display("\n   shortest CS high time = %0t ns", min_cs_high);

        if (errors == 0) $display("\n===== ALL TESTS PASSED =====");
        else             $display("\n===== %0d TEST(S) FAILED =====", errors);
        $finish;
    end
endmodule
