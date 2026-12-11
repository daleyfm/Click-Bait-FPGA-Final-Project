// Reusable moving obstacle for the deep-water section of the fishing game.
// Uses the EXACT existing underwater_bomb_renderer.v sprite.
// Coordinates for bomb and hook are WORLD positions; VGA input is world Y.
module deep_water_bomb #(
    parameter [10:0] WORLD_Y = 11'd510,
    parameter [9:0] START_X = 10'd300,
    parameter [2:0] FRAMES_PER_STEP = 3'd3,
    parameter [2:0] START_PHASE = 3'd0,
    parameter START_RIGHT = 1'b1,
    parameter [9:0] X_MIN = 10'd215,
    parameter [9:0] X_MAX = 10'd420
)(
    input wire CLOCK_50,
    input wire reset_n,
    input wire frame_tick,
    input wire active,
    input wire reeling,
    input wire [9:0] hook_x,
    input wire [10:0] hook_y,
    input wire [9:0] pixel_x,
    input wire [10:0] pixel_world_y,
    output reg [9:0] bomb_x,
    output wire [10:0] bomb_y,
    output wire collision,
    output wire pixel_on,
    output wire [7:0] pixel_r,
    output wire [7:0] pixel_g,
    output wire [7:0] pixel_b
);

    reg [2:0] frame_counter;
    reg moving_right;

    assign bomb_y = WORLD_Y;

    // Independent horizontal drift; no extra clock is generated.
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            bomb_x <= START_X;
            frame_counter <= START_PHASE;
            moving_right <= START_RIGHT;
        end
        else if (active && frame_tick) begin
            if (frame_counter == FRAMES_PER_STEP - 3'd1) begin
                frame_counter <= 3'd0;
                if (moving_right) begin
                    if (bomb_x < X_MAX)
                        bomb_x <= bomb_x + 10'd1;
                    else begin
                        moving_right <= 1'b0;
                        bomb_x <= bomb_x - 10'd1;
                    end
                end
                else begin
                    if (bomb_x > X_MIN)
                        bomb_x <= bomb_x - 10'd1;
                    else begin
                        moving_right <= 1'b1;
                        bomb_x <= bomb_x + 10'd1;
                    end
                end
            end
            else
                frame_counter <= frame_counter + 3'd1;
        end
    end

    // Same 32x32 bounding box as the original bomb.
    assign collision = active &&
        (bomb_x < hook_x + 10'd15) &&
        (bomb_x + 10'd32 > hook_x) &&
        (bomb_y < hook_y + 11'd15) &&
        (bomb_y + 11'd32 > hook_y);

    // Reuse original bomb's exact sprite and red-on-hit feedback.
    underwater_bomb_renderer artwork (
        .pixel_x(pixel_x),
        .pixel_y(pixel_world_y),
        .bomb_x(bomb_x),
        .bomb_y(bomb_y),
        .hook_hit(collision && reeling),
        .pixel_on(pixel_on),
        .pixel_r(pixel_r),
        .pixel_g(pixel_g),
        .pixel_b(pixel_b)
    );
endmodule
