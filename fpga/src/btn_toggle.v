// =====================================================================
// btn_toggle.v  -  Button debounce + toggle on every press
// ---------------------------------------------------------------------
// BTN2 reads 0 when pressed, 1 when released (10k pull-up on TriPi).
// A mechanical button bounces for a few ms (0-1-0-1...).
// A change is accepted only if the input stays the same for 10 ms.
// Every new press inverts ctrl (0 -> 1 -> 0 ...).
//   ctrl = 0 : RL = 10 kOhm      ctrl = 1 : RL = ~1 kOhm
// =====================================================================
module btn_toggle #(
    parameter STABLE_CLKS = 500000       // 10 ms @ 50 MHz
)(
    input  wire clk,
    input  wire rst,
    input  wire btn_n,                   // raw button, 0 = pressed
    output reg  ctrl                     // toggles on every press
);
    reg        s1, s2;                   // 2 flip-flops: synchronizer
    reg        stable;                   // debounced state, 1 = pressed
    reg [19:0] cnt;                      // how long the input has been different

    always @(posedge clk) begin
        if (rst) begin
            s1 <= 1'b0; s2 <= 1'b0; stable <= 1'b0; cnt <= 20'd0; ctrl <= 1'b0;
        end else begin
            s1 <= ~btn_n;                // invert: 1 = pressed
            s2 <= s1;
            if (s2 == stable) begin
                cnt <= 20'd0;            // no change, clear the counter
            end else if (cnt == STABLE_CLKS - 1) begin
                cnt    <= 20'd0;
                stable <= s2;            // stable for 10 ms: accept it
                if (s2) ctrl <= ~ctrl;   // toggle on a new PRESS
            end else begin
                cnt <= cnt + 20'd1;      // still different, keep counting
            end
        end
    end
endmodule
