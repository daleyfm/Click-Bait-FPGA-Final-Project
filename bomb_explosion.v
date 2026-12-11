module bomb_explosion (
    input wire CLOCK_50,
    input wire reset_n,
    input wire frame_tick,
    input wire bomb_hit,

    input wire [9:0] bomb_x,
    input wire [9:0] bomb_y,

    input wire [9:0] pixel_x,
    input wire [9:0] pixel_y,

    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);

    // =====================================
    // ANIMATION REGISTERS
    // =====================================

    reg explosion_active;
    reg [5:0] explosion_frame;

    reg [9:0] center_x;
    reg [9:0] center_y;

    always @(posedge CLOCK_50 or negedge reset_n) begin

        if (!reset_n) begin
            explosion_active <= 1'b0;
            explosion_frame <= 6'd0;
            center_x <= 10'd320;
            center_y <= 10'd240;
        end

        else begin

            // Every distinct bomb_hit pulse starts a fresh blast.
            // This also guarantees the final (third-life) blast is complete
            // before the gameplay FSM switches to the GAME OVER overlay.
            if (bomb_hit) begin
                explosion_active <= 1'b1;
                explosion_frame <= 6'd0;
                center_x <= bomb_x + 10'd16;
                center_y <= bomb_y + 10'd16;
            end
            else if (explosion_active && frame_tick) begin

                if (explosion_frame == 6'd47) begin
                    explosion_active <= 1'b0;
                    explosion_frame <= 6'd0;
                end

                else begin
                    explosion_frame <= explosion_frame + 6'd1;
                end

            end
        end
    end

    // =====================================
    // DISTANCE FROM EXPLOSION CENTER
    // =====================================

    wire [10:0] dx;
    wire [10:0] dy;

    assign dx = (pixel_x >= center_x) ?
        ({1'b0, pixel_x} - {1'b0, center_x}) :
        ({1'b0, center_x} - {1'b0, pixel_x});

    assign dy = (pixel_y >= center_y) ?
        ({1'b0, pixel_y} - {1'b0, center_y}) :
        ({1'b0, center_y} - {1'b0, pixel_y});

    // =====================================
    // ROUNDED DISTANCE
    // =====================================

    // Approximate circular distance using:
    // larger coordinate + half smaller coordinate
    //
    // This creates a rounded octagonal shape
    // without multiplication or square roots.

    wire [10:0] distance;

    assign distance = (dx > dy) ?
        dx + (dy >> 1) :
        dy + (dx >> 1);

    // =====================================
    // JAGGED OUTER SHAPE
    // =====================================

    reg [10:0] spike_bonus;

    always @(*) begin

        // Create large points along horizontal,
        // vertical, and diagonal directions.

        if ((dx < (dy >> 2)) ||
            (dy < (dx >> 2))) begin

            spike_bonus = 11'd42;

        end

        else if ((dx <= dy + (dy >> 2)) &&
                 (dy <= dx + (dx >> 2))) begin

            spike_bonus = 11'd55;

        end

        else begin

            spike_bonus = 11'd12;

        end

    end

    // =====================================
    // EXPANDING EXPLOSION RADIUS
    // =====================================

    reg [10:0] outer_radius;
    reg [10:0] shaped_radius;

    always @(*) begin

        if (explosion_frame < 6'd3)
            outer_radius = 11'd0;

        else if (explosion_frame < 6'd24)
            outer_radius =
                ({5'd0, explosion_frame} - 11'd3)
                * 11'd30;

        else
            outer_radius = 11'd650;

        shaped_radius = outer_radius + spike_bonus;

    end

    // =====================================
    // FIREBALL DRAWING
    // =====================================

    always @(*) begin

        pixel_on = 1'b0;
        pixel_r = 8'd0;
        pixel_g = 8'd0;
        pixel_b = 8'd0;

        if (explosion_active) begin

            // ---------------------------------
            // PHASE 1: WHITE FLASH
            // Frames 0-2
            // ---------------------------------

            if (explosion_frame < 6'd3) begin

                pixel_on = 1'b1;

                pixel_r = 8'd255;
                pixel_g = 8'd255;
                pixel_b = 8'd255;

            end

            // ---------------------------------
            // PHASE 2: EXPANDING FIREBALL
            // Frames 3-23
            // ---------------------------------

            else if (explosion_frame < 6'd24) begin

                if (distance <= shaped_radius) begin

                    pixel_on = 1'b1;

                    // Outer dark red outline
                    if (distance + 11'd20 >=
                        shaped_radius) begin

                        pixel_r = 8'd200;
                        pixel_g = 8'd35;
                        pixel_b = 8'd0;

                    end

                    // Outer orange flames
                    else if (distance >
                             (outer_radius >> 1)) begin

                        pixel_r = 8'd255;
                        pixel_g = 8'd100;
                        pixel_b = 8'd0;

                    end

                    // Bright yellow inner fire
                    else if (distance >
                             (outer_radius >> 2)) begin

                        pixel_r = 8'd255;
                        pixel_g = 8'd210;
                        pixel_b = 8'd30;

                    end

                    // White-hot center
                    else begin

                        pixel_r = 8'd255;
                        pixel_g = 8'd255;
                        pixel_b = 8'd215;

                    end

                end

            end

            // ---------------------------------
            // PHASE 3: ENTIRE SCREEN ENGULFED
            // Frames 24-33
            // ---------------------------------

            else if (explosion_frame < 6'd34) begin

                pixel_on = 1'b1;

                // Central bright fireball
                if (distance < 11'd180) begin

                    pixel_r = 8'd255;
                    pixel_g = 8'd245;
                    pixel_b = 8'd120;

                end

                // Orange surrounding fire
                else if (distance < 11'd350) begin

                    pixel_r = 8'd255;
                    pixel_g = 8'd130;
                    pixel_b = 8'd0;

                end

                // Dark red outer blast
                else begin

                    pixel_r = 8'd185;
                    pixel_g = 8'd35;
                    pixel_b = 8'd0;

                end

            end

            // ---------------------------------
            // PHASE 4: SHRINKING SMOKE CLOUD
            // Frames 34-47
            // ---------------------------------

            else begin

                // Shrink from a large cloud
                // until the game is visible again.
                if (distance <
                    (11'd48 -
                     {5'd0, explosion_frame})
                     * 11'd45) begin

                    pixel_on = 1'b1;

                    if (distance <
                        (11'd48 -
                         {5'd0, explosion_frame})
                         * 11'd22) begin

                        // Dark smoke center
                        pixel_r = 8'd65;
                        pixel_g = 8'd50;
                        pixel_b = 8'd50;

                    end

                    else begin

                        // Red-hot edges
                        pixel_r = 8'd150;
                        pixel_g = 8'd45;
                        pixel_b = 8'd20;

                    end

                end

            end

        end

    end

endmodule

			
	