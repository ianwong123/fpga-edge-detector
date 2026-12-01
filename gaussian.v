module gaussian #(
    parameter MAX_WIDTH = 640
)(
    input               clk,
    input               reset,
    input       [9:0]   img_width,
    input       [7:0]   img_in, 
    output reg  [7:0]   img_out
);

    // slide in the horizontal kernel [1, 2, 1]
    reg [7:0] h0, h1, h2;
    wire [9:0] blur_h = h0 + (h1 << 1) + h2;

    // Track input pixel coordinates (x_in, y_in) i.e W x H
    // The purpose is to properly align the img and the kernel 
    reg [9:0]  x_in;
    reg [15:0] y_in;
    reg        started;

    always @(posedge clk) begin
        if (reset) begin
            h0      <= 8'd0;
            h1      <= 8'd0;
            h2      <= 8'd0;
            x_in    <= 10'd0;
            y_in    <= 16'd0;
            started <= 1'b0;
        end else begin
            h0 <= img_in;
            h1 <= h0;
            h2 <= h1;

            if (!started) begin
                started <= 1'b1;
                x_in    <= 10'd0;
                y_in    <= 16'd0;
            end else if (x_in == img_width - 1'b1) begin
                x_in<= 10'd0;
                y_in <= y_in + 1'b1;
            end else begin
                x_in <= x_in + 1'b1;
            end
        end
    end

    // When h0 holds (y_in, x_in), blur_h = h0 + 2*h1 + h2 is centered at:
    // col_center = x_in - 1 (valid when x_in >= 2)
    wire [9:0] buf_addr = (x_in == 10'd0) ? (img_width - 1'b1) : (x_in - 1'b1);

    // Line buffers storing previous two rows of blur_h
    reg [9:0] line_buf1 [0:MAX_WIDTH - 1];
    reg [9:0] line_buf2 [0:MAX_WIDTH - 1];

    wire [9:0] row0 = line_buf2[buf_addr];
    wire [9:0] row1 = line_buf1[buf_addr];
    wire [9:0] row2 = blur_h;

    wire [11:0] blur_v = row0 + (row1 << 1) + row2;

    // output pixel corresponds to center (y_in - 1, x_in - 1)
    // valid condition:
    //   y_center >= 1  => y_in >= 2
    //   1 <= x_center <= img_width - 2 => 2 <= x_in <= img_width - 1
    wire valid_center = started && (y_in >= 16'd2) && (x_in >= 10'd2);

    integer i;
    always @(posedge clk) begin
        if (reset) begin
            img_out <= 8'd0;
            for (i = 0; i < MAX_WIDTH; i = i + 1) begin
                line_buf1[i] <= 10'd0;
                line_buf2[i] <= 10'd0;
            end
        end else if (started) begin
            // update line buffers at the exact center column of blur_h
            line_buf2[buf_addr] <= line_buf1[buf_addr];
            line_buf1[buf_addr] <= blur_h;

            // output blurred pixel for inside coordinates, 0 for borders
            if (valid_center)
                // shift bit by 4
                img_out <= blur_v[11:4]; 
            else
                img_out <= 8'd0;
        end
    end

endmodule
