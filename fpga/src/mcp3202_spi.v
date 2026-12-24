// =====================================================================
// mcp3202_spi.v  -  SPI master (FSM) for the MCP3202 ADC
// ---------------------------------------------------------------------
// While start = 1 and the module is idle, it takes one conversion.
//   ch = 0 -> CH0 (source / output vo),  ch = 1 -> CH1 (input vin)
// When finished, data holds the 12-bit result and done is 1 for 1 clk.
//
// SCLK = 50 MHz / (2 * CLK_DIV);  CLK_DIV = 32 -> 781.25 kHz (max 0.9 MHz)
//
// One conversion takes 17 SCLK periods (bit_cnt = 0..16):
//   0..3  : FPGA -> ADC (MOSI)  Start=1, SGL/DIFF=1, ODD/SIGN=ch, MSBF=1
//   4     : ADC -> FPGA (MISO)  null bit, ignored
//   5..16 : ADC -> FPGA (MISO)  B11 ... B0 (MSB first)
// The ADC reads MOSI on the RISING edge of SCLK and changes MISO on the
// FALLING edge, so MISO is sampled on the rising edge here.
// =====================================================================
module mcp3202_spi #(
    parameter CLK_DIV = 32               // clk cycles per half SCLK period
)(
    input  wire        clk,              // 50 MHz
    input  wire        rst,              // 1 = reset
    input  wire        start,            // 1 = start a conversion when idle
    input  wire        ch,               // channel to convert
    output reg         cs_n,             // ADC chip select (active low)
    output reg         sclk,             // SPI clock
    output reg         mosi,             // FPGA -> ADC
    input  wire        miso,             // ADC -> FPGA
    output reg  [11:0] data,             // conversion result (0..4095)
    output reg         data_ch,          // channel that data belongs to
    output reg         done              // 1 for one clk when data is ready
);
    // --- states ---
    localparam IDLE   = 3'd0;   // wait
    localparam LOW    = 3'd1;   // half period with SCLK = 0
    localparam HIGH   = 3'd2;   // half period with SCLK = 1
    localparam FINISH = 3'd3;   // raise CS after the last bit
    localparam GAP    = 3'd4;   // keep CS high for a while (ADC needs >= 500 ns)

    reg [2:0]  state;
    reg [5:0]  div_cnt;          // half period counter (0..CLK_DIV-1)
    reg [4:0]  bit_cnt;          // current SCLK period (0..16)
    reg [3:0]  cmd;              // 4 command bits for the ADC
    reg [11:0] shreg;            // bits from MISO are collected here
    reg        ch_q;             // channel latched at the start

    // tick: a half period has passed (1 every CLK_DIV clk)
    wire tick = (div_cnt == CLK_DIV - 1);

    always @(posedge clk) begin
        if (rst) begin
            state   <= IDLE;
            cs_n    <= 1'b1;
            sclk    <= 1'b0;
            mosi    <= 1'b0;
            done    <= 1'b0;
            div_cnt <= 6'd0;
            bit_cnt <= 5'd0;
            cmd     <= 4'd0;
            shreg   <= 12'd0;
            data    <= 12'd0;
            data_ch <= 1'b0;
            ch_q    <= 1'b0;
        end else begin
            done <= 1'b0;                       // 0 by default

            // half period counter: cleared when idle and on tick
            if (state == IDLE || tick) div_cnt <= 6'd0;
            else                       div_cnt <= div_cnt + 6'd1;

            case (state)
            IDLE: begin
                if (start) begin
                    cs_n    <= 1'b0;            // select the ADC
                    sclk    <= 1'b0;
                    ch_q    <= ch;
                    cmd     <= {1'b1, 1'b1, ch, 1'b1}; // Start,SGL,ODD,MSBF
                    mosi    <= 1'b1;            // first bit (Start=1) is ready right away
                    bit_cnt <= 5'd0;
                    state   <= LOW;
                end
            end

            LOW: begin                          // waiting with SCLK = 0
                if (tick) begin
                    sclk <= 1'b1;               // RISING edge
                    if (bit_cnt >= 5)           // 5..16 -> data bits
                        shreg <= {shreg[10:0], miso};   // shift left, append the new bit
                    state <= HIGH;
                end
            end

            HIGH: begin                         // waiting with SCLK = 1
                if (tick) begin
                    sclk <= 1'b0;               // FALLING edge
                    if (bit_cnt == 5'd16) begin
                        state <= FINISH;        // 17 periods done
                    end else begin
                        bit_cnt <= bit_cnt + 5'd1;
                        mosi    <= cmd[2];      // next command bit
                        cmd     <= {cmd[2:0], 1'b0}; // shift the command left
                        state   <= LOW;
                    end
                end
            end

            FINISH: begin
                if (tick) begin
                    cs_n    <= 1'b1;            // release the ADC
                    data    <= shreg;           // output the result
                    data_ch <= ch_q;
                    done    <= 1'b1;
                    state   <= GAP;
                end
            end

            GAP: begin
                if (tick) state <= IDLE;        // waited 640 ns, ready
            end

            default: state <= IDLE;
            endcase
        end
    end
endmodule
