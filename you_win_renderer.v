// Full-screen YOU WIN overlay. Press KEY[1] to dismiss via the gameplay FSM.
// Plain Verilog-2001, 5x7 bitmap letters and a simple prize graphic.
module you_win_renderer (
    input wire [9:0] pixel_x,
    input wire [9:0] pixel_y,
    input wire active,
    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);
    reg [7:0] letter;
    reg [34:0] font_bitmap;
    reg [4:0] row_bits;
    reg [3:0] letter_index;
    reg [2:0] glyph_col, glyph_row;
    reg [9:0] offset_x;

    function [34:0] glyph;
        input [7:0] character;
        begin
            case (character)
                "Y": glyph = {5'b10001, 5'b10001, 5'b01010, 5'b00100, 5'b00100, 5'b00100, 5'b00100};
                "O": glyph = {5'b01110, 5'b10001, 5'b10001, 5'b10001, 5'b10001, 5'b10001, 5'b01110};
                "U": glyph = {5'b10001, 5'b10001, 5'b10001, 5'b10001, 5'b10001, 5'b10001, 5'b01110};
                "W": glyph = {5'b10001, 5'b10001, 5'b10001, 5'b10101, 5'b10101, 5'b10101, 5'b01010};
                "I": glyph = {5'b11111, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b11111};
                "N": glyph = {5'b10001, 5'b11001, 5'b10101, 5'b10101, 5'b10011, 5'b10001, 5'b10001};
                "P": glyph = {5'b11110, 5'b10001, 5'b10001, 5'b11110, 5'b10000, 5'b10000, 5'b10000};
                "R": glyph = {5'b11110, 5'b10001, 5'b10001, 5'b11110, 5'b10100, 5'b10010, 5'b10001};
                "E": glyph = {5'b11111, 5'b10000, 5'b10000, 5'b11110, 5'b10000, 5'b10000, 5'b11111};
                "S": glyph = {5'b01111, 5'b10000, 5'b10000, 5'b01110, 5'b00001, 5'b00001, 5'b11110};
                "K": glyph = {5'b10001, 5'b10010, 5'b10100, 5'b11000, 5'b10100, 5'b10010, 5'b10001};
                "1": glyph = {5'b00100, 5'b01100, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b01110};
                default: glyph = 35'd0;
            endcase
        end
    endfunction

    always @(*) begin
        pixel_on = 1'b0;
        pixel_r = 8'd0; pixel_g = 8'd0; pixel_b = 8'd0;
        letter = " "; font_bitmap = 35'd0; row_bits = 5'd0;
        letter_index = 4'd0; glyph_col = 3'd0; glyph_row = 3'd0;
        offset_x = 10'd0;

        if (active) begin
            // Opaque deep-navy backdrop, framed with gold.
            pixel_on = 1'b1;
            pixel_r = 8'd5; pixel_g = 8'd33; pixel_b = 8'd67;
            if (pixel_y >= 10'd370) begin
                pixel_r = 8'd5; pixel_g = 8'd73; pixel_b = 8'd106;
            end
            if (pixel_x >= 10'd55 && pixel_x < 10'd585 &&
                (pixel_y >= 10'd72 && pixel_y < 10'd77 ||
                 pixel_y >= 10'd390 && pixel_y < 10'd395)) begin
                pixel_r = 8'd240; pixel_g = 8'd185; pixel_b = 8'd48;
            end
            if ((pixel_x >= 10'd55 && pixel_x < 10'd60 ||
                 pixel_x >= 10'd580 && pixel_x < 10'd585) &&
                pixel_y >= 10'd72 && pixel_y < 10'd395) begin
                pixel_r = 8'd240; pixel_g = 8'd185; pixel_b = 8'd48;
            end
            // Large 7-character title: "YOU WIN" at 8x scale.
            if (pixel_x >= 10'd96 && pixel_x < 10'd544 &&
                pixel_y >= 10'd126 && pixel_y < 10'd182) begin
                offset_x = pixel_x - 10'd96;
                letter_index = offset_x[8:6];
                case (letter_index)
                    4'd0: letter = "Y";
                    4'd1: letter = "O";
                    4'd2: letter = "U";
                    4'd3: letter = " ";
                    4'd4: letter = "W";
                    4'd5: letter = "I";
                    4'd6: letter = "N";
                    default: letter = " ";
                endcase
                if (offset_x[5:0] >= 6'd12 && offset_x[5:0] < 6'd52) begin
                    glyph_col = (offset_x[5:0] - 6'd12) >> 3;
                    glyph_row = (pixel_y - 10'd126) >> 3;
                    font_bitmap = glyph(letter);
                    row_bits = (font_bitmap >> ((6 - glyph_row) * 5));
                    if (row_bits[4 - glyph_col]) begin
                        pixel_r = 8'd255; pixel_g = 8'd222; pixel_b = 8'd87;
                    end
                end
            end
            // Stylized gold chest emblem underneath the title.
            if (pixel_x >= 10'd267 && pixel_x < 10'd373 &&
                pixel_y >= 10'd209 && pixel_y < 10'd278) begin
                pixel_r = 8'd115; pixel_g = 8'd60; pixel_b = 8'd27;
                if (pixel_y >= 10'd209 && pixel_y < 10'd229) begin
                    pixel_r = 8'd167; pixel_g = 8'd92; pixel_b = 8'd36;
                end
                if (pixel_y >= 10'd228 && pixel_y < 10'd236 ||
                    pixel_y >= 10'd268 && pixel_y < 10'd276 ||
                    pixel_x < 10'd276 || pixel_x >= 10'd364) begin
                    pixel_r = 8'd242; pixel_g = 8'd188; pixel_b = 8'd61;
                end
                if (pixel_x >= 10'd314 && pixel_x < 10'd326 &&
                    pixel_y >= 10'd227 && pixel_y < 10'd248) begin
                    pixel_r = 8'd255; pixel_g = 8'd226; pixel_b = 8'd117;
                end
            end
            // PRESS KEY 1: 11 cells at 32px width, 4x scale.
            if (pixel_x >= 10'd144 && pixel_x < 10'd496 &&
                pixel_y >= 10'd319 && pixel_y < 10'd347) begin
                offset_x = pixel_x - 10'd144;
                letter_index = offset_x[8:5];
                case (letter_index)
                    4'd0: letter = "P";
                    4'd1: letter = "R";
                    4'd2: letter = "E";
                    4'd3: letter = "S";
                    4'd4: letter = "S";
                    4'd5: letter = " ";
                    4'd6: letter = "K";
                    4'd7: letter = "E";
                    4'd8: letter = "Y";
                    4'd9: letter = " ";
                    4'd10: letter = "1";
                    default: letter = " ";
                endcase
                if (offset_x[4:0] >= 5'd6 && offset_x[4:0] < 5'd26) begin
                    glyph_col = (offset_x[4:0] - 5'd6) >> 2;
                    glyph_row = (pixel_y - 10'd319) >> 2;
                    font_bitmap = glyph(letter);
                    row_bits = font_bitmap >> ((6 - glyph_row) * 5);
                    if (row_bits[4 - glyph_col]) begin
                        pixel_r = 8'd243; pixel_g = 8'd251; pixel_b = 8'd255;
                    end
                end
            end
        end
    end
endmodule
