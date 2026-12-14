`timescale 1ns/1ps
// sobel_nms_threshold.v
module sobel_nms_threshold # (
    parameter MAX_WIDTH = 640
) (
    input               clk,
    input               reset,
    input       [9:0]   img_width,
    input       [7:0]   img_in,
    output      [7:0]   img_out
);
    wire [7:0] sobel_mag;
    wire [1:0] sobel_dir;
    wire [7:0] nms_out;

    sobel #(.MAX_WIDTH(MAX_WIDTH)) u_sobel (
        .clk(clk), .reset(reset), .img_width(img_width), .img_in(img_in),
        .mag_out(sobel_mag), .dir_out(sobel_dir));

    nms #(.MAX_WIDTH(MAX_WIDTH), .AFTER_SOBEL(1)) u_nms (
        .clk(clk), .reset(reset), .img_width(img_width),
        .mag_in(sobel_mag), .dir_in(sobel_dir), .img_out(nms_out));

    threshold_hystersis #(.MAX_WIDTH(MAX_WIDTH), .AFTER_SOBEL_NMS(1)) u_th (
        .clk(clk), .reset(reset), .img_width(img_width),
        .nms_in(nms_out), .img_out(img_out));
endmodule