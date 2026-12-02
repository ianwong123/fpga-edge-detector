module sobel # (
    parameter MAX_WIDTH = 640
)(
    input               clk,
    input               reset,
    input       [9:0]   img_width,
    input       [7:0]   img_in,
    // output reg  [7:0]   img_out,   
    output reg  [7:0]   mag_out,
    output reg  [1:0]   dir_out

);

    reg [7:0] h0, h1, h2;
    // because hd causes negative numbers, it must be signed
    // e.g.: 50 - 200 = -150
    wire signed [8:0] hd = {1'b0, h0} - {1'b0, h2};
    // hs is 255 * 4 = 1020, unsigned, so 10 bits is sufficient
    wire [9:0] hs = h2 + (h1 << 1) + h0;

    // keeps track of the width of the image (cols)
    reg [9:0]   x_in;
    // keeps track of the height of the image (rows)
    reg [15:0]  y_in;
    reg         started;
    
    always @(posedge clk) begin
        if (reset) begin
            h0 <= 8'd0;
            h1 <= 8'd0;
            h2 <= 8'd0;
            x_in <= 10'd0;
            y_in <= 16'd0;
            started <= 1'b0;
        end else begin
            h0 <= img_in;
            h1 <= h0;
            h2 <= h1;
            // if started, set the counters to 0 and start to 1
            if (!started) begin
                x_in <= 10'd0;
                y_in <= 16'd0;
                started <= 1'b1;
            // if col counter has reached the end of the image
            // then wrap it around into a new row (increment row by 1)
            // and set the starting point to 0
            end else if (x_in == img_width - 1'b1) begin
                x_in <= 10'd0;
                y_in <= y_in + 1'b1;
            // if not reached, just incremenet the cols
            end else begin
                x_in <= x_in + 1'b1;
            end 
        end
    end

    wire [9:0] buf_addr = (x_in == 10'd0) ? (img_width - 1'b1) : (x_in - 1'b1);
    reg signed [8:0] hd_buf1 [0:MAX_WIDTH - 1];
    reg signed [8:0] hd_buf2 [0:MAX_WIDTH - 1];
    reg        [9:0] hs_buf1 [0:MAX_WIDTH - 1];
    reg        [9:0] hs_buf2 [0:MAX_WIDTH - 1];

    always @(posedge clk) begin
        if (started) begin
            hd_buf2[buf_addr] <= hd_buf1[buf_addr];
            hd_buf1[buf_addr] <= hd;
            hs_buf2[buf_addr] <= hs_buf1[buf_addr];
            hs_buf1[buf_addr] <= hs;
        end
    end 
    // y - 1
    wire signed [9:0] hd_row0 = hd_buf2[buf_addr];
    // y
    wire signed [9:0] hd_row1 = hd_buf1[buf_addr];
    // y + 1
    wire signed [9:0] hd_row2 = hd;
    wire signed [10:0] gx = hd_row0 + (hd_row1 <<< 1) + hd_row2;

    // y - 1
    wire [9:0] hs_row0 = hs_buf2[buf_addr];
    // y
    wire [9:0] hs_row1 = hs_buf1[buf_addr];
    // y + 1
    wire [9:0] hs_row2 = hs;
    wire signed [10:0] gy = {1'b0, hs_row2} - {1'b0, hs_row0};

    // if gx and gy is negative, flip the sign to positive
    wire [9:0] abs_gx = (gx < 0) ? -gx : gx;
    wire [9:0] abs_gy = (gy < 0) ? -gy : gy;
    wire [10:0] sum_abs = abs_gx + abs_gy;
    // if magnitude (strength) is more than 255, then cap at 255
    // else remain as is 
    wire [7:0] mag = (sum_abs > 11'd255) ? 8'd255 : sum_abs[7:0];
    wire [16:0] gy_scaled = {7'd0, abs_gy} << 7;
    wire [18:0] thresh_53 = 19'd53 * abs_gx;
    wire [18:0] thresh_309 = 19'd309 * abs_gx;

    wire valid_center = started && (x_in >= 10'd2) && (y_in >= 16'd2);
    always @(posedge clk) begin
        if (reset) begin
            mag_out <= 8'd0;
            dir_out <= 2'd0;
        // mag_out <= mag;
        end else if (valid_center) begin
            mag_out <= mag;
            if (gy_scaled <= thresh_53)
                dir_out <= 2'd0;
            else if (gy_scaled >= thresh_309)
                dir_out <= 2'd2;
            else if ((gx > 0 && gy > 0) || (gx < 0 && gy < 0))
                dir_out <= 2'd1;
            else 
                dir_out <= 2'd3;
        end else begin 
            mag_out <= 8'd0;
            dir_out <= 2'd0;
        end
    end
endmodule