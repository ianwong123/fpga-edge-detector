`timescale 1ns/1ps

module tb_rgb_to_gray;
    reg tb_clk;
    reg tb_reset;
    reg [23:0] tb_img_in;
    wire [7:0] tb_img_out;
    integer in_file, out_file, scan_status;

    rgb_to_gray dut (
        .clk(tb_clk),
        .reset(tb_reset),
        .img_in(tb_img_in),
        .img_out(tb_img_out)
    );
    initial tb_clk = 0;
    always #5 tb_clk = ~tb_clk;

    initial begin
        // $dumpfile("rgb_to_gray_wave.vcd");
        // $dumpvars(0, tb_rgb_to_gray);
        in_file = $fopen("input_rgb.hex", "r");
        out_file = $fopen("output_gray.hex", "w");

        tb_reset = 1;
        tb_img_in = 0;
        #20;
        tb_reset = 0;

        while (!$feof(in_file)) begin
            scan_status = $fscanf(in_file, "%h\n", tb_img_in);
            if(scan_status == 1) begin
                @(posedge tb_clk);
                #1;
                $fdisplay(out_file, "%02x", tb_img_out);
            end
        end

        $fclose(in_file);
        $fclose(out_file);
        $display("Done!");
        $finish;
    end
endmodule