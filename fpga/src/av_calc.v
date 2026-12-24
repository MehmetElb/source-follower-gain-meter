// =====================================================================
// av_calc.v  -  Gain calculation:  Av = vo / vin = pp_out / pp_in
// ---------------------------------------------------------------------
// Fixed point: the result is kept as an integer multiplied by 1000:
//     av_x1000 = (pp_out * 1000) / pp_in
//     e.g. Av = 0.950  ->  av_x1000 = 950  ->  "0.950" on the display
//
// Long division (restoring), 1 bit per clk, 22 steps.
//   q : starts as the dividend; bits leave on the left while quotient
//       bits enter on the right
//   r : remainder
// If pp_in is too small (no input signal), valid = 0.
// =====================================================================
module av_calc #(
    parameter MIN_PP = 40                // pp_in below this = "no signal"
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        start,            // 1 = start the calculation
    input  wire [11:0] pp_out,           // CH0 peak-to-peak (vo)
    input  wire [11:0] pp_in,            // CH1 peak-to-peak (vin)
    output reg  [13:0] av_x1000,         // 0..9999
    output reg         valid,            // 1 = result is valid
    output reg         done              // 1 for one clk when the result is ready
);
    reg  [21:0] q;                       // dividend -> quotient (22 bits)
    reg  [12:0] r;                       // remainder
    reg  [11:0] d;                       // divisor (pp_in)
    reg  [4:0]  i;                       // steps left
    reg         busy;

    // append the leftmost dividend bit to the remainder ("bring down" in long division)
    wire [12:0] r_shift = {r[11:0], q[21]};

    always @(posedge clk) begin
        if (rst) begin
            q <= 22'd0; r <= 13'd0; d <= 12'd0; i <= 5'd0; busy <= 1'b0;
            av_x1000 <= 14'd0; valid <= 1'b0; done <= 1'b0;
        end else begin
            done <= 1'b0;
            if (!busy) begin
                if (start) begin
                    q    <= pp_out * 22'd1000;   // multiply by 1000 (4 095 000 at most)
                    r    <= 13'd0;
                    d    <= pp_in;
                    i    <= 5'd22;
                    busy <= 1'b1;
                end
            end else if (i != 5'd0) begin
                // one division step: does the divisor fit?
                if (r_shift >= {1'b0, d}) begin
                    r <= r_shift - {1'b0, d};    // it fits: subtract
                    q <= {q[20:0], 1'b1};        // quotient bit = 1
                end else begin
                    r <= r_shift;                // it does not fit
                    q <= {q[20:0], 1'b0};        // quotient bit = 0
                end
                i <= i - 5'd1;
            end else begin
                // finished: q now holds the quotient
                if (q > 22'd9999) av_x1000 <= 14'd9999;  // does not fit on the display
                else              av_x1000 <= q[13:0];
                valid <= (d >= MIN_PP);
                done  <= 1'b1;
                busy  <= 1'b0;
            end
        end
    end
endmodule
