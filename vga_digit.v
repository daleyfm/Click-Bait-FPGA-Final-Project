module vga_digit (
    input [3:0] digit,
    input [9:0] pixel_x,
    input [9:0] pixel_y,
    input [9:0] digit_x,
    input [9:0] digit_y,
    output reg pixel_on
);

    reg [6:0] segments;
    reg [9:0] x;
    reg [9:0] y;

    // Seven-segment digit patterns.
    // Segment order: a, b, c, d, e, f, g
    always @(*) begin
        case (digit)
            4'd0: segments = 7'b1111110;
            4'd1: segments = 7'b0110000;
            4'd2: segments = 7'b1101101;
            4'd3: segments = 7'b1111001;
            4'd4: segments = 7'b0110011;
            4'd5: segments = 7'b1011011;
            4'd6: segments = 7'b1011111;
            4'd7: segments = 7'b1110000;
            4'd8: segments = 7'b1111111;
            4'd9: segments = 7'b1111011;
            default: segments = 7'b0000000;
        endcase
    end

    always @(*) begin
        x = pixel_x - digit_x;
        y = pixel_y - digit_y;

        pixel_on = 1'b0;

        if (pixel_x >= digit_x && pixel_x < digit_x + 10'd16 &&
            pixel_y >= digit_y && pixel_y < digit_y + 10'd28) begin

            // Top horizontal segment
            if (segments[6] && y < 10'd4 &&
                x >= 10'd3 && x < 10'd13)
                pixel_on = 1'b1;

            // Upper-right segment
            if (segments[5] && x >= 10'd12 &&
                y >= 10'd3 && y < 10'd14)
                pixel_on = 1'b1;

            // Lower-right segment
            if (segments[4] && x >= 10'd12 &&
                y >= 10'd14 && y < 10'd25)
                pixel_on = 1'b1;

            // Bottom horizontal segment
            if (segments[3] && y >= 10'd24 &&
                x >= 10'd3 && x < 10'd13)
                pixel_on = 1'b1;

            // Lower-left segment
            if (segments[2] && x < 10'd4 &&
                y >= 10'd14 && y < 10'd25)
                pixel_on = 1'b1;

            // Upper-left segment
            if (segments[1] && x < 10'd4 &&
                y >= 10'd3 && y < 10'd14)
                pixel_on = 1'b1;

            // Middle horizontal segment
            if (segments[0] && y >= 10'd12 && y < 10'd16 &&
                x >= 10'd3 && x < 10'd13)
                pixel_on = 1'b1;

        end
    end

endmodule