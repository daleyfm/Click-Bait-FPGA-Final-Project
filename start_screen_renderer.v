// VGA title screen for the CLICK BAIT fishing game. Plain Verilog-2001.
// Combinational graphics only: the central FSM decides when it is visible.
module start_screen_renderer (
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
    reg [2:0] column, row;
    reg [9:0] prompt_x;
    reg draw_title, draw_prompt;

    // 5x7 pixel glyphs, top row first.
    function [34:0] glyph;
        input [7:0] character;
        begin
            case (character)
                "C": glyph = {5'b01110, 5'b10001, 5'b10000, 5'b10000, 5'b10000, 5'b10001, 5'b01110};
                "L": glyph = {5'b10000, 5'b10000, 5'b10000, 5'b10000, 5'b10000, 5'b10000, 5'b11111};
                "I": glyph = {5'b11111, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b11111};
                "K": glyph = {5'b10001, 5'b10010, 5'b10100, 5'b11000, 5'b10100, 5'b10010, 5'b10001};
                "B": glyph = {5'b11110, 5'b10001, 5'b10001, 5'b11110, 5'b10001, 5'b10001, 5'b11110};
                "A": glyph = {5'b01110, 5'b10001, 5'b10001, 5'b11111, 5'b10001, 5'b10001, 5'b10001};
                "T": glyph = {5'b11111, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b00100};
                "P": glyph = {5'b11110, 5'b10001, 5'b10001, 5'b11110, 5'b10000, 5'b10000, 5'b10000};
                "R": glyph = {5'b11110, 5'b10001, 5'b10001, 5'b11110, 5'b10100, 5'b10010, 5'b10001};
                "E": glyph = {5'b11111, 5'b10000, 5'b10000, 5'b11110, 5'b10000, 5'b10000, 5'b11111};
                "S": glyph = {5'b01111, 5'b10000, 5'b10000, 5'b01110, 5'b00001, 5'b00001, 5'b11110};
                "Y": glyph = {5'b10001, 5'b10001, 5'b01010, 5'b00100, 5'b00100, 5'b00100, 5'b00100};
                "1": glyph = {5'b00100, 5'b01100, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b01110};
                default: glyph = 35'd0; // space
            endcase
        end
    endfunction

    always @(*) begin
        pixel_on = 1'b0;
        pixel_r = 8'd0;
        pixel_g = 8'd0;
        pixel_b = 8'd0;
        letter = " ";
        font_bitmap = 35'd0;
        row_bits = 5'd0;
        column = 3'd0;
        row = 3'd0;
        prompt_x = 10'd0;
        draw_title = 1'b0;
        draw_prompt = 1'b0;

        if (active) begin
            // Opaque background: completely covers the running game.
            pixel_on = 1'b1;
            pixel_r = 8'd8;
            pixel_g = 8'd31;
            pixel_b = 8'd66;

            if (pixel_y >= 10'd355) begin
                pixel_r = 8'd0;
                pixel_g = 8'd79;
                pixel_b = 8'd136;
            end

            // Thin decorative divider beneath the title.
            if (pixel_y >= 10'd255 && pixel_y < 10'd261 &&
                pixel_x >= 10'd95 && pixel_x < 10'd545) begin
                pixel_r = 8'd0;
                pixel_g = 8'd201;
                pixel_b = 8'd219;
            end

            // Prompt box behind PRESS KEY 1.
            if (pixel_x >= 10'd130 && pixel_x < 10'd510 &&
                pixel_y >= 10'd287 && pixel_y < 10'd345) begin
                pixel_r = 8'd19;
                pixel_g = 8'd61;
                pixel_b = 8'd100;
                if (pixel_x < 10'd134 || pixel_x >= 10'd506 ||
                    pixel_y < 10'd291 || pixel_y >= 10'd341) begin
                    pixel_r = 8'd0;
                    pixel_g = 8'd214;
                    pixel_b = 8'd219;
                end
            end

            // CLICK BAIT: 10 cells, each 64 px wide, scaled 8x.
            // pixel_x[9:6] identifies the character without division.
            if (pixel_y >= 10'd174 && pixel_y < 10'd230 &&
                pixel_x[5:0] >= 6'd12 && pixel_x[5:0] < 6'd52) begin
                case (pixel_x[9:6])
                    4'd0: letter = "C";
                    4'd1: letter = "L";
                    4'd2: letter = "I";
                    4'd3: letter = "C";
                    4'd4: letter = "K";
                    4'd5: letter = " ";
                    4'd6: letter = "B";
                    4'd7: letter = "A";
                    4'd8: letter = "I";
                    4'd9: letter = "T";
                    default: letter = " ";
                endcase
                column = (pixel_x[5:0] - 6'd12) >> 3;
                row = (pixel_y - 10'd174) >> 3;
                draw_title = 1'b1;
            end

            // PRESS KEY 1: 11 cells of 32 px, scaled 4x, centered.
            if (pixel_x >= 10'd144 && pixel_x < 10'd496 &&
                pixel_y >= 10'd301 && pixel_y < 10'd329) begin
                prompt_x = pixel_x - 10'd144;
                if (prompt_x[4:0] >= 5'd6 && prompt_x[4:0] < 5'd26) begin
                    case (prompt_x[9:5])
                        5'd0:  letter = "P";
                        5'd1:  letter = "R";
                        5'd2:  letter = "E";
                        5'd3:  letter = "S";
                        5'd4:  letter = "S";
                        5'd5:  letter = " ";
                        5'd6:  letter = "K";
                        5'd7:  letter = "E";
                        5'd8:  letter = "Y";
                        5'd9:  letter = " ";
                        5'd10: letter = "1";
                        default: letter = " ";
                    endcase
                    column = (prompt_x[4:0] - 5'd6) >> 2;
                    row = (pixel_y - 10'd301) >> 2;
                    draw_prompt = 1'b1;
                end
            end

            if (draw_title || draw_prompt) begin
                font_bitmap = glyph(letter);
                case (row)
                    3'd0: row_bits = font_bitmap[34:30];
                    3'd1: row_bits = font_bitmap[29:25];
                    3'd2: row_bits = font_bitmap[24:20];
                    3'd3: row_bits = font_bitmap[19:15];
                    3'd4: row_bits = font_bitmap[14:10];
                    3'd5: row_bits = font_bitmap[9:5];
                    3'd6: row_bits = font_bitmap[4:0];
                    default: row_bits = 5'd0;
                endcase
                if (column < 3'd5 && row_bits[4 - column]) begin
                    if (draw_title) begin
                        pixel_r = 8'd255;
                        pixel_g = 8'd224;
                        pixel_b = 8'd87;
                    end else begin
                        pixel_r = 8'd245;
                        pixel_g = 8'd250;
                        pixel_b = 8'd255;
                    end
                end
            end
        end
    end
endmodule
