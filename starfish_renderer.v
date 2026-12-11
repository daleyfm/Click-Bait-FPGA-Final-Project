// Simple 32x32 orange pixel-art starfish. Pure combinational VGA renderer.
module starfish_renderer (
    input wire [9:0] pixel_x,
    input wire [10:0] pixel_y,
    input wire [9:0] star_x,
    input wire [10:0] star_y,
    output reg pixel_on
);
    wire [9:0] dx;
    wire [10:0] dy;
    assign dx = pixel_x - star_x;
    assign dy = pixel_y - star_y;

    always @(*) begin
        pixel_on = 1'b0;
        if (pixel_x >= star_x && pixel_x < star_x + 10'd32 &&
            pixel_y >= star_y && pixel_y < star_y + 11'd32) begin
            // Central body and five broad arms.
            if ((dx >= 10'd11 && dx < 10'd22 && dy >= 10'd10 && dy < 10'd22) ||
                (dx >= 10'd13 && dx < 10'd19 && dy >= 10'd1  && dy < 10'd14) ||
                (dx >= 10'd2  && dx < 10'd15 && dy >= 10'd8  && dy < 10'd16) ||
                (dx >= 10'd17 && dx < 10'd30 && dy >= 10'd8  && dy < 10'd16) ||
                (dx >= 10'd7  && dx < 10'd15 && dy >= 10'd17 && dy < 10'd30) ||
                (dx >= 10'd17 && dx < 10'd25 && dy >= 10'd17 && dy < 10'd30))
                pixel_on = 1'b1;
        end
    end
endmodule
