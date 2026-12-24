// =====================================================================
// peak_detect.v  -  Peak-to-peak detector
// ---------------------------------------------------------------------
// Keeps the largest (maxv) and smallest (minv) sample of a 20 ms window.
// When the window ends (window_end = 1):
//     pp = maxv - minv   and   pp_valid is 1 for one clk.
// Then maxv/minv are cleared and a new window starts.
// =====================================================================
module peak_detect (
    input  wire        clk,
    input  wire        rst,
    input  wire        sample_valid,     // 1 = new sample
    input  wire [11:0] sample,           // sample (0..4095)
    input  wire        window_end,       // 1 = end of window
    output reg  [11:0] pp,               // peak-to-peak value of the last window
    output reg         pp_valid          // 1 for one clk when pp is updated
);
    reg [11:0] maxv;                     // largest so far
    reg [11:0] minv;                     // smallest so far

    always @(posedge clk) begin
        if (rst) begin
            maxv     <= 12'd0;
            minv     <= 12'hFFF;
            pp       <= 12'd0;
            pp_valid <= 1'b0;
        end else begin
            pp_valid <= 1'b0;
            if (window_end) begin
                // end of window: output the result
                if (maxv > minv) pp <= maxv - minv;
                else             pp <= 12'd0;     // 0 if there was no sample
                pp_valid <= 1'b1;
                // new window: start with the sample if one arrives right now
                if (sample_valid) begin
                    maxv <= sample;
                    minv <= sample;
                end else begin
                    maxv <= 12'd0;
                    minv <= 12'hFFF;
                end
            end else if (sample_valid) begin
                if (sample > maxv) maxv <= sample;   // larger?
                if (sample < minv) minv <= sample;   // smaller?
            end
        end
    end
endmodule
