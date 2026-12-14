`timescale 1ns/1ps
// tb_final.v
module tb_sobel_nms_threshold;
    reg        tb_clk;
    reg        tb_reset;
    reg  [9:0] tb_img_width;
    reg  [7:0] tb_img_in;
    wire [7:0] tb_img_out;

    integer in_file, out_file, dim_file, scan_status;
    integer clk_cnt, width_val, dummy_h;

    sobel_nms_threshold dut (
        .clk       (tb_clk),
        .reset     (tb_reset),
        .img_width (tb_img_width),
        .img_in    (tb_img_in),
        .img_out   (tb_img_out)
    );

    initial tb_clk = 0;
    always #5 tb_clk = ~tb_clk;

    initial begin
        dim_file = $fopen("dims.txt", "r");
        scan_status = $fscanf(dim_file, "%d %d", width_val, dummy_h);
        $fclose(dim_file);

        in_file  = $fopen("output_gaussian.hex", "r");
        out_file = $fopen("output_final.hex", "w");

        tb_reset = 1;
        tb_img_in = 0;
        tb_img_width = width_val[9:0];
        clk_cnt = 0;
        #20;
        tb_reset = 0;

        while (!$feof(in_file)) begin
            scan_status = $fscanf(in_file, "%h\n", tb_img_in);
            if (scan_status == 1) begin
                @(posedge tb_clk);
                #1;
                clk_cnt = clk_cnt + 1;
                if (clk_cnt > (3 * tb_img_width) + 8)
                    $fdisplay(out_file, "%02x", tb_img_out);
            end
        end

        tb_img_in = 0;
        repeat (8) begin
            @(posedge tb_clk);
            #1;
            $fdisplay(out_file, "%02x", tb_img_out);
        end

        repeat (3 * tb_img_width) begin
            $fdisplay(out_file, "00");
        end

        $fclose(in_file);
        $fclose(out_file);
        $display("Done!");
        $finish;
    end
endmodule