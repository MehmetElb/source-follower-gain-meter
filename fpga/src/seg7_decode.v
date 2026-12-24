// =====================================================================
// seg7_decode.v  -  Digit to 7-segment code
// ---------------------------------------------------------------------
// Common-anode display: a segment lights up when it is driven to 0.
// seg_n = {a, b, c, d, e, f, g}
//          a
//        f   b
//          g
//        e   c
//          d
// 0..9 : digit,  A : "-" (dash),  anything else : blank
// =====================================================================
module seg7_decode (
    input  wire [3:0] val,
    output reg  [6:0] seg_n
);
    always @(*) begin
        case (val)
            4'd0:    seg_n = 7'b0000001;
            4'd1:    seg_n = 7'b1001111;
            4'd2:    seg_n = 7'b0010010;
            4'd3:    seg_n = 7'b0000110;
            4'd4:    seg_n = 7'b1001100;
            4'd5:    seg_n = 7'b0100100;
            4'd6:    seg_n = 7'b0100000;
            4'd7:    seg_n = 7'b0001111;
            4'd8:    seg_n = 7'b0000000;
            4'd9:    seg_n = 7'b0000100;
            4'hA:    seg_n = 7'b1111110;   // "-" only g is on
            default: seg_n = 7'b1111111;   // all off
        endcase
    end
endmodule
