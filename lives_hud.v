// Three pixel-art hearts in the top-left of the 640x480 VGA image.
// A gray heart means that life has already been lost.
// Plain Verilog-2001, combinational renderer only.
module lives_hud (
    input wire [9:0] pixel_x,
    input wire [9:0] pixel_y,
    input wire [1:0] lives,
    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);
    reg [3:0] dx, dy;
    reg [1:0] heart_number;
    reg selected;
    reg shape_on;

    always @(*) begin
        pixel_on = 1'b0;
        pixel_r = 8'd0;
        pixel_g = 8'd0;
        pixel_b = 8'd0;
        selected = 1'b0;
        heart_number = 2'd0;
        dx = 4'd0;
        dy = 4'd0;
        shape_on = 1'b0;

        if ((pixel_y >= 10'd20) && (pixel_y < 10'd34)) begin
            dy = pixel_y - 10'd20;
            if ((pixel_x >= 10'd18) && (pixel_x < 10'd32)) begin
                dx = pixel_x - 10'd18;
                heart_number = 2'd1;
                selected = 1'b1;
            end else if ((pixel_x >= 10'd44) && (pixel_x < 10'd58)) begin
                dx = pixel_x - 10'd44;
                heart_number = 2'd2;
                selected = 1'b1;
            end else if ((pixel_x >= 10'd70) && (pixel_x < 10'd84)) begin
                dx = pixel_x - 10'd70;
                heart_number = 2'd3;
                selected = 1'b1;
            end
        end

        // Two rounded lobes at top and a tapering point at bottom.
        if (selected) begin
            if ((dy >= 4'd1 && dy < 4'd4 &&
                 ((dx >= 4'd1 && dx < 4'd6) ||
                  (dx >= 4'd8 && dx < 4'd13))) ||
                (dy >= 4'd4 && dy < 4'd7 && dx >= 4'd1 && dx < 4'd13) ||
                (dy >= 4'd7 && dy < 4'd9 && dx >= 4'd3 && dx < 4'd11) ||
                (dy >= 4'd9 && dy < 4'd11 && dx >= 4'd5 && dx < 4'd9) ||
                (dy == 4'd11 && dx >= 4'd6 && dx < 4'd8))
                shape_on = 1'b1;
        end

        if (shape_on) begin
            pixel_on = 1'b1;
            if (lives >= heart_number) begin
                pixel_r = 8'd255;
                pixel_g = 8'd65;
                pixel_b = 8'd70;
            end else begin
                pixel_r = 8'd65;
                pixel_g = 8'd80;
                pixel_b = 8'd92;
            end
        end
    end
endmodule
