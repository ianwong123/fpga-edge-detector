// threshold_hystersis.v
module threshold_hystersis # (
    parameter MAX_WIDTH = 640,
    parameter T_HIGH    = 100,
    parameter T_LOW     = 40,
    parameter AFTER_SOBEL_NMS   = 0
) (
    input               clk,
    input               reset,
    input       [9:0]   img_width,
    input       [7:0]   nms_in,
    output reg  [7:0]   img_out
);
    reg [9:0] x_in;
    reg       started;

    // for double thresholding, we let 
    // 2 = strong, 1 = weak, 0 = none
    wire [1:0] threshold = (nms_in >= T_HIGH) ? 2'd2 : (nms_in >= T_LOW) ? 2'd1 : 2'd0;

    always @(posedge clk) begin
        if (reset) begin
            x_in <= 10'd0;
            started <= 1'b0;
        end else if (!started) begin
            x_in <= 10'd0;
            started <= 1'b1;
        end else if (x_in == img_width - 1'b1) begin
            x_in <= 10'd0;
        end else begin
            x_in <= x_in + 1'b1;
        end 
    end

    wire [9:0] buf_addr = (x_in == 10'd0) ? (img_width - 1'b1) : (x_in - 1'b1);
    reg [9:0] threshold_buf1 [0:MAX_WIDTH - 1];
    reg [9:0] threshold_buf2 [0:MAX_WIDTH - 1];

    always @(posedge clk) begin
        if (started) begin
            threshold_buf2[buf_addr] <= threshold_buf1[buf_addr];
            threshold_buf1[buf_addr] <= threshold;
        end
    end

    reg [1:0] r0c0, r0c1, r0c2;
    reg [1:0] r1c0, r1c1, r1c2; 
    reg [1:0] r2c0, r2c1, r2c2;
 
    always @(posedge clk) begin
        if (reset) begin
            {r0c0, r0c1, r0c2} <= 6'd0;
            {r1c0, r1c1, r1c2} <= 6'd0;
            {r2c0, r2c1, r2c2} <= 6'd0;
        end else begin
            r0c0 <= threshold_buf2[buf_addr];  r0c1 <= r0c0;  r0c2 <= r0c1;
            r1c0 <= threshold_buf1[buf_addr];  r1c1 <= r1c0;  r1c2 <= r1c1;
            r2c0 <= threshold;                 r2c1 <= r2c0;  r2c2 <= r2c1;
        end
    end
 
    // compare 8 neighbours to find strong or not
    wire any_strong = (r0c0 == 2'd2) | (r0c1 == 2'd2) | (r0c2 == 2'd2) |
                      (r1c0 == 2'd2) |                  (r1c2 == 2'd2) |
                      (r2c0 == 2'd2) | (r2c1 == 2'd2) | (r2c2 == 2'd2);
 
    // find center pixel
    reg [11:0] waittimer;
    reg [9:0]  cx;
    reg [15:0] cy;
    wire [11:0] latency = AFTER_SOBEL_NMS ? (img_width * 3) + 12'd8 : img_width + 12'd2;
    wire center_live = (waittimer == latency);
 
    always @(posedge clk) begin
        if (reset) begin
            waittimer <= 12'd0;
            cx <= 10'd0;
            cy <= 16'd0;
        end else if (!center_live) begin
            waittimer <= waittimer + 1'b1;
        end else if (cx == img_width - 1'b1) begin
            cx <= 10'd0;
            cy <= cy + 1'b1;
        end else begin
            cx <= cx + 1'b1;
        end
    end
 
    wire valid_center = center_live && (cx >= 10'd3) && (cx <= img_width - 10'd4) && (cy >= 16'd3);
 
    // decide the pixel
    always @(posedge clk) begin
        if (reset)
            img_out <= 8'd0;
        else if (valid_center && (r1c1 == 2'd2))
            img_out <= 8'd255;
        else if (valid_center && (r1c1 == 2'd1) && any_strong)
            img_out <= 8'd255;
        else
            img_out <= 8'd0;
    end
endmodule
    
