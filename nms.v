`timescale 1ns/1ps

module nms # (
    parameter MAX_WIDTH   = 640,
    parameter AFTER_SOBEL = 0
) (
    input               clk,
    input               reset,
    input       [9:0]   img_width,
    input       [7:0]   mag_in,
    input       [1:0]   dir_in,
    output reg  [7:0]   img_out
);

    // column counter, used to address the line buffers
    reg [9:0]       x_in;
    reg             started;

    always @(posedge clk) begin
        if (reset) begin
            x_in <= 10'd0;
            started <= 1'b0;
        end else begin
            if (!started) begin
                x_in <= 10'd0;
                started <= 1'b1;
            end else if (x_in == img_width - 1'b1) begin
                x_in <= 10'd0;
            end else begin
                x_in <= x_in + 1'b1;
            end
        end
    end

    // line buffers: 2 previous rows of mag_in, 1 previous row of dir_in
    wire [9:0] buf_addr = (x_in == 10'd0) ? (img_width - 1'b1) : (x_in - 1'b1);
    reg [7:0] mag_buf1 [0:MAX_WIDTH - 1];
    reg [7:0] mag_buf2 [0:MAX_WIDTH - 1];
    reg [1:0] dir_buf1 [0:MAX_WIDTH - 1];

    always @(posedge clk) begin
        if (started) begin
            mag_buf2[buf_addr] <= mag_buf1[buf_addr];
            mag_buf1[buf_addr] <= mag_in;
            dir_buf1[buf_addr] <= dir_in;
        end
    end

    // top row
    reg [7:0] m_row0_col0, m_row0_col1, m_row0_col2;
    // mid row
    reg [7:0] m_row1_col0, m_row1_col1, m_row1_col2;
    // bot row
    reg [7:0] m_row2_col0, m_row2_col1, m_row2_col2;
    // center direction
    reg [1:0] d_row1_col0, d_row1_col1;

    always @(posedge clk) begin
        if (reset) begin
            {m_row0_col0, m_row0_col1, m_row0_col2} <= 24'd0;
            {m_row1_col0, m_row1_col1, m_row1_col2} <= 24'd0;
            {m_row2_col0, m_row2_col1, m_row2_col2} <= 24'd0;
            {d_row1_col0, d_row1_col1}              <= 4'd0;
        end else begin
            m_row0_col0 <= mag_buf2[buf_addr];
            m_row0_col1 <= m_row0_col0;
            m_row0_col2 <= m_row0_col1;

            m_row1_col0 <= mag_buf1[buf_addr];
            m_row1_col1 <= m_row1_col0;
            m_row1_col2 <= m_row1_col1;

            m_row2_col0 <= mag_in;
            m_row2_col1 <= m_row2_col0;
            m_row2_col2 <= m_row2_col1;

            d_row1_col0 <= dir_buf1[buf_addr];
            d_row1_col1 <= d_row1_col0;
        end
    end

    reg [7:0] n1, n2;
    always @(*) begin
        case (d_row1_col1)
            2'd0: begin
                n1 = m_row1_col2;
                n2 = m_row1_col0;
            end
            2'd1: begin
                n1 = m_row0_col2;
                n2 = m_row2_col0;
            end
            2'd2: begin
                n1 = m_row0_col1;
                n2 = m_row2_col1;
            end
            2'd3: begin
                n1 = m_row0_col0;
                n2 = m_row2_col2;
            end
        endcase
    end

    // position of the pixel currently in the centre of the window (m_row1_col1)
    // the first pixel has to travel 2 stages from for NMS
    // the first stage passes through sobel (W + 2) . ie it takes 642 clocks 
    // the second stage passes through nms (W + 3). ie it takes 643 clocks 
    // in total it takes 1285 clock cycles to reach the 640W imageco
    reg [10:0] waittimer;
    reg [9:0]  cx;
    reg [15:0] cy;
    wire [10:0] latency = AFTER_SOBEL ? (img_width << 1) + 11'd5 : img_width + 11'd2;
    wire center_live = (waittimer == latency);

    always @(posedge clk) begin
        if (reset) begin
            waittimer <= 11'd0;
            cx     <= 10'd0;
            cy     <= 16'd0;
        end else if (!center_live) begin
            waittimer <= waittimer + 1'b1;
        end else if (cx == img_width - 1'b1) begin
            cx <= 10'd0;
            cy <= cy + 1'b1;
        end else begin
            cx <= cx + 1'b1;
        end
    end

    wire valid_center = center_live && (cx >= 10'd2) && (cx <= img_width - 10'd3) && (cy >= 16'd2);

    always @(posedge clk) begin
        if (reset) begin
            img_out <= 8'd0;
        end else if (valid_center && (m_row1_col1 >= n1) && (m_row1_col1 >= n2)) begin
            img_out <= m_row1_col1;
        end else begin
            img_out <= 8'd0;
        end
    end
endmodule