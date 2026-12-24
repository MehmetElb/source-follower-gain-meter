// =====================================================================
// display_mux.v  -  4-digit display scanning (multiplexing)
// ---------------------------------------------------------------------
// All 4 digits share the segment pins, so only one is lit at a time.
// They are switched fast enough for the eye to see all of them.
//   Each digit is on for 2^16 clk = 1.3 ms, full scan 5.2 ms (~190 Hz).
//
// digits = {D0, D1, D2, D3}, 4 bits each. D0 is the LEFTMOST digit.
// dp_on  = decimal point of {D0, D1, D2, D3} (1 = on)
// dig_n  : digit select, 0 = on (base of the PNP transistor)
//          dig_n[0] = D0 (leftmost) ... dig_n[3] = D3 (rightmost)
// =====================================================================
module display_mux #(
    parameter REFRESH_BITS = 18
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] digits,
    input  wire [3:0]  dp_on,
    output wire [6:0]  seg_n,            // {a,b,c,d,e,f,g}, 0 = on
    output wire        dp_n,             // decimal point, 0 = on
    output reg  [3:0]  dig_n             // 0 = digit selected
);
    reg [REFRESH_BITS-1:0] cnt;          // free-running counter
    wire [1:0] sel = cnt[REFRESH_BITS-1 : REFRESH_BITS-2]; // top 2 bits: which digit

    reg [3:0] nib;                       // digit currently shown
    reg       dp;                        // its decimal point

    always @(posedge clk) begin
        if (rst) cnt <= 0;
        else     cnt <= cnt + 1'b1;
    end

    always @(*) begin
        case (sel)
            2'd0:    begin nib = digits[15:12]; dp = dp_on[3]; dig_n = 4'b1110; end // D0
            2'd1:    begin nib = digits[11:8];  dp = dp_on[2]; dig_n = 4'b1101; end // D1
            2'd2:    begin nib = digits[7:4];   dp = dp_on[1]; dig_n = 4'b1011; end // D2
            default: begin nib = digits[3:0];   dp = dp_on[0]; dig_n = 4'b0111; end // D3
        endcase
    end

    seg7_decode u_dec (.val(nib), .seg_n(seg_n));
    assign dp_n = ~dp;                   // active low
endmodule
