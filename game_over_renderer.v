// A full-screen GAME OVER screen without a bitmap or ROM initialization file.
// 5x7 pixel font scaled 8x, centered on a 640x480 VGA screen.
// Remains purely combinational: the gameplay FSM controls its visibility.
module game_over_renderer (
    input wire [9:0] pixel_x,
    input wire [9:0] pixel_y,
    input wire active,
    input wire [7:0] frames_elapsed, // approx 0..179 during GAME_OVER
    input wire [15:0] total_score, // lifetime earned points, capped at 65,000
    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);
    reg [5:0] letter_x;
    reg [5:0] letter_y;
    reg selected_letter;
    reg [3:0] letter;
    reg [2:0] column;
    reg [2:0] row;
    reg [4:0] bits;
    reg title_pixel;
    reg [9:0] progress_end;
    reg [3:0] score_letter;
    reg [5:0] score_local_x;
    reg [2:0] score_col;
    reg [2:0] score_row;
    reg [4:0] score_bits;
    reg score_text_pixel;
    reg score_letter_selected;

    wire [3:0] digit_10000, digit_1000, digit_100, digit_10, digit_1;
    wire p10000, p1000, p100, p10, p1;
    assign digit_10000 = total_score / 17'd10000;
    assign digit_1000 = (total_score / 17'd1000) % 17'd10;
    assign digit_100 = (total_score / 17'd100) % 17'd10;
    assign digit_10 = (total_score / 17'd10) % 17'd10;
    assign digit_1 = total_score % 17'd10;

    // Reuse the same 7-segment VGA glyphs as the in-game money counter.
    vga_digit final_digit_10000 (
        .digit(digit_10000), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .digit_x(10'd328), .digit_y(10'd284), .pixel_on(p10000));
    vga_digit final_digit_1000 (
        .digit(digit_1000), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .digit_x(10'd348), .digit_y(10'd284), .pixel_on(p1000));
    vga_digit final_digit_100 (
        .digit(digit_100), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .digit_x(10'd368), .digit_y(10'd284), .pixel_on(p100));
    vga_digit final_digit_10 (
        .digit(digit_10), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .digit_x(10'd388), .digit_y(10'd284), .pixel_on(p10));
    vga_digit final_digit_1 (
        .digit(digit_1), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .digit_x(10'd408), .digit_y(10'd284), .pixel_on(p1));

    // letters: 0 G, 1 A, 2 M, 3 E, 4 SPACE, 5 O, 6 V, 7 E, 8 R
    function [4:0] glyph_row;
        input [3:0] letter_code;
        input [2:0] row_number;
        begin
            glyph_row = 5'b00000;
            case (letter_code)
                4'd0: begin // G
                    case (row_number)
                        3'd0: glyph_row = 5'b01111;
                        3'd1: glyph_row = 5'b10000;
                        3'd2: glyph_row = 5'b10000;
                        3'd3: glyph_row = 5'b10111;
                        3'd4: glyph_row = 5'b10001;
                        3'd5: glyph_row = 5'b10001;
                        3'd6: glyph_row = 5'b01111;
                    endcase
                end
                4'd1: begin // A
                    case (row_number)
                        3'd0: glyph_row = 5'b01110;
                        3'd1: glyph_row = 5'b10001;
                        3'd2: glyph_row = 5'b10001;
                        3'd3: glyph_row = 5'b11111;
                        3'd4: glyph_row = 5'b10001;
                        3'd5: glyph_row = 5'b10001;
                        3'd6: glyph_row = 5'b10001;
                    endcase
                end
                4'd2: begin // M
                    case (row_number)
                        3'd0: glyph_row = 5'b10001;
                        3'd1: glyph_row = 5'b11011;
                        3'd2: glyph_row = 5'b10101;
                        3'd3: glyph_row = 5'b10101;
                        3'd4: glyph_row = 5'b10001;
                        3'd5: glyph_row = 5'b10001;
                        3'd6: glyph_row = 5'b10001;
                    endcase
                end
                4'd3, 4'd7: begin // E
                    case (row_number)
                        3'd0: glyph_row = 5'b11111;
                        3'd1: glyph_row = 5'b10000;
                        3'd2: glyph_row = 5'b10000;
                        3'd3: glyph_row = 5'b11110;
                        3'd4: glyph_row = 5'b10000;
                        3'd5: glyph_row = 5'b10000;
                        3'd6: glyph_row = 5'b11111;
                    endcase
                end
                4'd5: begin // O
                    case (row_number)
                        3'd0: glyph_row = 5'b01110;
                        3'd1: glyph_row = 5'b10001;
                        3'd2: glyph_row = 5'b10001;
                        3'd3: glyph_row = 5'b10001;
                        3'd4: glyph_row = 5'b10001;
                        3'd5: glyph_row = 5'b10001;
                        3'd6: glyph_row = 5'b01110;
                    endcase
                end
                4'd6: begin // V
                    case (row_number)
                        3'd0: glyph_row = 5'b10001;
                        3'd1: glyph_row = 5'b10001;
                        3'd2: glyph_row = 5'b10001;
                        3'd3: glyph_row = 5'b10001;
                        3'd4: glyph_row = 5'b10001;
                        3'd5: glyph_row = 5'b01010;
                        3'd6: glyph_row = 5'b00100;
                    endcase
                end
                4'd8: begin // R
                    case (row_number)
                        3'd0: glyph_row = 5'b11110;
                        3'd1: glyph_row = 5'b10001;
                        3'd2: glyph_row = 5'b10001;
                        3'd3: glyph_row = 5'b11110;
                        3'd4: glyph_row = 5'b10100;
                        3'd5: glyph_row = 5'b10010;
                        3'd6: glyph_row = 5'b10001;
                    endcase
                end
                4'd9: begin // S
                    case (row_number)
                        3'd0: glyph_row = 5'b01111;
                        3'd1: glyph_row = 5'b10000;
                        3'd2: glyph_row = 5'b10000;
                        3'd3: glyph_row = 5'b01110;
                        3'd4: glyph_row = 5'b00001;
                        3'd5: glyph_row = 5'b00001;
                        3'd6: glyph_row = 5'b11110;
                    endcase
                end
                4'd10: begin // C
                    case (row_number)
                        3'd0: glyph_row = 5'b01111;
                        3'd1: glyph_row = 5'b10000;
                        3'd2: glyph_row = 5'b10000;
                        3'd3: glyph_row = 5'b10000;
                        3'd4: glyph_row = 5'b10000;
                        3'd5: glyph_row = 5'b10000;
                        3'd6: glyph_row = 5'b01111;
                    endcase
                end
                default: glyph_row = 5'b00000; // space
            endcase
        end
    endfunction

    always @(*) begin
        pixel_on = 1'b0;
        pixel_r = 8'd0;
        pixel_g = 8'd0;
        pixel_b = 8'd0;
        letter_x = 6'd0;
        letter_y = 6'd0;
        selected_letter = 1'b0;
        letter = 4'd4;
        column = 3'd0;
        row = 3'd0;
        bits = 5'd0;
        title_pixel = 1'b0;
        score_letter = 4'd4;
        score_local_x = 6'd0;
        score_col = 3'd0;
        score_row = 3'd0;
        score_bits = 5'd0;
        score_text_pixel = 1'b0;
        score_letter_selected = 1'b0;
        progress_end = 10'd520 - {1'b0, frames_elapsed, 1'b0};

        if (active) begin
            // Every visible VGA pixel gets an opaque dark-red backdrop.
            pixel_on = 1'b1;
            pixel_r = 8'd28;
            pixel_g = 8'd12;
            pixel_b = 8'd25;

            // Two dramatic horizontal bands behind the title.
            if ((pixel_y >= 10'd176 && pixel_y < 10'd187) ||
                (pixel_y >= 10'd261 && pixel_y < 10'd272)) begin
                pixel_r = 8'd115;
                pixel_g = 8'd25;
                pixel_b = 8'd27;
            end

            // "GAME OVER" at (104,192), glyphs 5x7 scaled 8x.
            // Fixed ranges avoid division/modulo in the VGA pixel path.
            if (pixel_y >= 10'd192 && pixel_y < 10'd248) begin
                letter_y = pixel_y - 10'd192;
                if (pixel_x >= 10'd104 && pixel_x < 10'd144) begin
                    letter = 4'd0; letter_x = pixel_x - 10'd104;
                    selected_letter = 1'b1;
                end else if (pixel_x >= 10'd152 && pixel_x < 10'd192) begin
                    letter = 4'd1; letter_x = pixel_x - 10'd152;
                    selected_letter = 1'b1;
                end else if (pixel_x >= 10'd200 && pixel_x < 10'd240) begin
                    letter = 4'd2; letter_x = pixel_x - 10'd200;
                    selected_letter = 1'b1;
                end else if (pixel_x >= 10'd248 && pixel_x < 10'd288) begin
                    letter = 4'd3; letter_x = pixel_x - 10'd248;
                    selected_letter = 1'b1;
                end else if (pixel_x >= 10'd344 && pixel_x < 10'd384) begin
                    letter = 4'd5; letter_x = pixel_x - 10'd344;
                    selected_letter = 1'b1;
                end else if (pixel_x >= 10'd392 && pixel_x < 10'd432) begin
                    letter = 4'd6; letter_x = pixel_x - 10'd392;
                    selected_letter = 1'b1;
                end else if (pixel_x >= 10'd440 && pixel_x < 10'd480) begin
                    letter = 4'd7; letter_x = pixel_x - 10'd440;
                    selected_letter = 1'b1;
                end else if (pixel_x >= 10'd488 && pixel_x < 10'd528) begin
                    letter = 4'd8; letter_x = pixel_x - 10'd488;
                    selected_letter = 1'b1;
                end
            end
            if (selected_letter) begin
                column = letter_x[5:3];
                row = letter_y[5:3];
                bits = glyph_row(letter, row);
                if (bits[4 - column])
                    title_pixel = 1'b1;
            end

            if (title_pixel) begin
                pixel_r = 8'd255;
                pixel_g = 8'd235;
                pixel_b = 8'd165;
            end

            // Lifetime total in the GAME OVER screen.
            // Text "SCORE" using the same 5x7 font, scaled 4x.
            if (pixel_y >= 10'd284 && pixel_y < 10'd312) begin
                score_row = (pixel_y - 10'd284) >> 2;
                if (pixel_x >= 10'd188 && pixel_x < 10'd208) begin
                    score_letter = 4'd9;  // S
                    score_local_x = pixel_x - 10'd188;
                    score_letter_selected = 1'b1;
                end else if (pixel_x >= 10'd212 && pixel_x < 10'd232) begin
                    score_letter = 4'd10; // C
                    score_local_x = pixel_x - 10'd212;
                    score_letter_selected = 1'b1;
                end else if (pixel_x >= 10'd236 && pixel_x < 10'd256) begin
                    score_letter = 4'd5; // O
                    score_local_x = pixel_x - 10'd236;
                    score_letter_selected = 1'b1;
                end else if (pixel_x >= 10'd260 && pixel_x < 10'd280) begin
                    score_letter = 4'd8; // R
                    score_local_x = pixel_x - 10'd260;
                    score_letter_selected = 1'b1;
                end else if (pixel_x >= 10'd284 && pixel_x < 10'd304) begin
                    score_letter = 4'd3; // E
                    score_local_x = pixel_x - 10'd284;
                    score_letter_selected = 1'b1;
                end
            end
            if (score_letter_selected) begin
                score_col = score_local_x[5:2];
                score_bits = glyph_row(score_letter, score_row);
                if (score_bits[4 - score_col])
                    score_text_pixel = 1'b1;
            end
            if (score_text_pixel) begin
                pixel_r = 8'd235;
                pixel_g = 8'd225;
                pixel_b = 8'd205;
            end
            // Five-digit lifetime total: 00000 through 65000.
            if (p10000 || p1000 || p100 || p10 || p1) begin
                pixel_r = 8'd255;
                pixel_g = 8'd235;
                pixel_b = 8'd60;
            end

            // Progress bar empties in about three seconds, then restarts.
            // Shift down to avoid the new final score.
            if ((pixel_y >= 10'd345 && pixel_y < 10'd359) &&
                (pixel_x >= 10'd157 && pixel_x < 10'd523)) begin
                pixel_r = 8'd115;
                pixel_g = 8'd100;
                pixel_b = 8'd95;
                if ((pixel_y >= 10'd348 && pixel_y < 10'd356) &&
                    (pixel_x >= 10'd160 && pixel_x < 10'd520)) begin
                    pixel_r = 8'd60;
                    pixel_g = 8'd20;
                    pixel_b = 8'd22;
                    if (pixel_x < progress_end) begin
                        pixel_r = 8'd255;
                        pixel_g = 8'd105;
                        pixel_b = 8'd35;
                    end
                end
            end
        end
    end
endmodule
