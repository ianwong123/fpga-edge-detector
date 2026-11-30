module rgb_to_gray (
    input                   clk,
    input                   reset,
    input       [23:0]      img_in,
    output reg  [7:0]       img_out
);
    wire        [7:0]       r = img_in[23:16];
    wire        [7:0]       g = img_in[15:8];
    wire        [7:0]       b = img_in[7:0];
    wire        [15:0]      gray_sum = (77 * r) + (150 * g) + (29 * b);

    always @(posedge clk) begin
        if (reset)
            img_out <= 8'b0;
        else
            img_out <= gray_sum[15:8];
    end
endmodule