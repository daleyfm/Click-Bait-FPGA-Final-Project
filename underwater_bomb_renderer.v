module underwater_bomb_renderer (
    input wire [9:0] pixel_x,
    input wire [10:0] pixel_y,

    input wire [9:0] bomb_x,
    input wire [10:0] bomb_y,
    input wire hook_hit,

    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);

    reg [9:0] dx;
    reg [10:0] dy;

    always @(*) begin

        pixel_on = 1'b0;

        pixel_r = 8'd0;
        pixel_g = 8'd0;
        pixel_b = 8'd0;

        dx = pixel_x - bomb_x;
        dy = pixel_y - bomb_y;

        // Limit drawing to 32 x 32 pixels
        if (pixel_x >= bomb_x &&
            pixel_x < bomb_x + 10'd32 &&
            pixel_y >= bomb_y &&
            pixel_y < bomb_y + 11'd32) begin

            // Main rounded body
            if (((dx >= 10'd8 && dx < 10'd24) &&
                 (dy >= 10'd4 && dy < 10'd28)) ||

                ((dx >= 10'd4 && dx < 10'd28) &&
                 (dy >= 10'd8 && dy < 10'd24))) begin

                pixel_on = 1'b1;
            end

            // Top and bottom projections
            if ((dx >= 10'd14 && dx < 10'd18) &&
                ((dy < 10'd8) || (dy >= 10'd24))) begin
                pixel_on = 1'b1;
            end

            // Left and right projections
            if ((dy >= 10'd14 && dy < 10'd18) &&
                ((dx < 10'd8) || (dx >= 10'd24))) begin
                pixel_on = 1'b1;
            end

            if (pixel_on) begin

                // Change color when touching the hook
                if (hook_hit) begin
                    pixel_r = 8'd255;
                    pixel_g = 8'd50;
                    pixel_b = 8'd50;
                end
                else begin
                    pixel_r = 8'd55;
                    pixel_g = 8'd65;
                    pixel_b = 8'd75;
                end

                // Small light reflection
                if ((dx >= 10'd10 && dx < 10'd14) &&
                    (dy >= 10'd9 && dy < 10'd13) &&
                    !hook_hit) begin

                    pixel_r = 8'd145;
                    pixel_g = 8'd155;
                    pixel_b = 8'd165;
                end

            end

        end

    end

endmodule	