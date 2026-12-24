// =====================================================================
// bin2bcd.v  -  Binary to 4-digit BCD (double dabble)
// ---------------------------------------------------------------------
// Example: bin = 950  ->  bcd = 0000 1001 0101 0000  (0, 9, 5, 0)
//          bcd[15:12] thousands, [11:8] hundreds, [7:4] tens, [3:0] ones
//
// For every input bit (14 rounds):
//   1) add 3 to every digit that is 5 or larger
//   2) shift everything left by 1 and bring in the next bit of bin
// The input must not exceed 9999.
// =====================================================================
module bin2bcd (
    input  wire [13:0] bin,
    output reg  [15:0] bcd
);
    integer k;
    always @(*) begin
        bcd = 16'd0;
        for (k = 13; k >= 0; k = k - 1) begin
            if (bcd[3:0]   >= 4'd5) bcd[3:0]   = bcd[3:0]   + 4'd3;
            if (bcd[7:4]   >= 4'd5) bcd[7:4]   = bcd[7:4]   + 4'd3;
            if (bcd[11:8]  >= 4'd5) bcd[11:8]  = bcd[11:8]  + 4'd3;
            if (bcd[15:12] >= 4'd5) bcd[15:12] = bcd[15:12] + 4'd3;
            bcd = {bcd[14:0], bin[k]};
        end
    end
endmodule
