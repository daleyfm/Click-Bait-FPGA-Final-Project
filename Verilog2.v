module vga_controller (
	input CLOCK_50,
	input reset_n,
	input raise_button_n,
	input lower_button_n,
    input left_button_n,
    input right_button_n,
	
	output VGA_CLK,
	output VGA_HS,
	output VGA_VS,
	output VGA_BLANK_N,
	output VGA_SYNC_N,
	
	output reg [7:0] VGA_R,
	output reg [7:0] VGA_G,
	output reg [7:0] VGA_B
);

// VGA clock generation
// divide the 50MHz clock by 2 to get 25 MHz

reg pixel_clk;

always @ (posedge CLOCK_50 or negedge reset_n)
begin
	if (!reset_n)
	
		pixel_clk <= 1'b0;
		
	else
	
		pixel_clk <= ~pixel_clk;
end

assign VGA_CLK = pixel_clk;

//horizontal and vertical counters

reg [9:0] h_count;
reg [9:0] v_count;

// ============================================================================
// CENTRAL GAMEPLAY FINITE STATE MACHINE
// ============================================================================
// One FSM owns: hook motion, horizontal steering, caught/unavailable fish flags,
// bomb-hit handling, and money rewards. Independent VGA/fish/bomb/starfish
// timing continues in parallel (not additional gameplay FSMs).
//
// START -> START_RELEASE -> READY -> REELING -> DELIVERY -> TOP -> LOWERING -> READY
//                  \-> BOMB_HIT -> REELING  (lives 2 or 1 remain)
//                  \-> LAST_BLAST -> GAME_OVER -> RESTART -> START (life 0)
// Bomb visuals continue independently; GAME_OVER is an overlay.
//
// Buttons: KEY[1]=reel, KEY[2]=lower, KEY[3]=left, KEY[0]=right.
// Reset is active-low reset_n, driven by ~SW[8] at the top level.

localparam [3:0] GAME_READY      = 4'd0;
localparam [3:0] GAME_REELING    = 4'd1;
localparam [3:0] GAME_BOMB_HIT   = 4'd2;
localparam [3:0] GAME_DELIVERY   = 4'd3;
localparam [3:0] GAME_TOP        = 4'd4;
localparam [3:0] GAME_LOWERING   = 4'd5;
localparam [3:0] GAME_LAST_BLAST = 4'd6;
localparam [3:0] GAME_OVER       = 4'd7;
localparam [3:0] GAME_RESTART    = 4'd8;
localparam [3:0] GAME_START      = 4'd9;
localparam [3:0] GAME_START_RELEASE = 4'd10;
localparam [3:0] GAME_WIN           = 4'd11;
localparam [3:0] GAME_WIN_RELEASE   = 4'd12;

// Testbench may override these timing parameters. Defaults are for hardware.
parameter [18:0] HOOK_MOVE_TICKS = 19'd499999; // ~100 hook pixels/sec
parameter [7:0] FINAL_BLAST_FRAMES = 8'd48;   // ~0.8 sec, existing animation
parameter [7:0] GAME_OVER_FRAMES = 8'd180;     // ~3 sec at 59.52 Hz

// Values for the two-bit lives register are 0..3.
localparam [1:0] STARTING_LIVES = 2'd3;
reg [3:0] game_state;
reg [1:0] lives;
reg [7:0] end_screen_counter;
wire game_over_visible;
wire scene_reset_n;
reg scene_reset_pulse;
assign game_over_visible = (game_state == GAME_OVER);
// A registered one-clock reset pulse restarts the game-world modules
// without interrupting the VGA pixel clock and scan counters.
assign scene_reset_n = reset_n && !scene_reset_pulse;

reg [9:0] hook_x;
reg [10:0] hook_y;
reg [18:0] reel_counter;
// Original boat: X=250..389 (140 pixels); hook X=280..370.
// Yacht after deep unlock: X=226..413 (188 pixels, ~4/3 as wide).
// Yacht hook left bound is 240 after the later steering-range adjustment.
localparam [9:0] HOOK_LEFT   = 10'd280;
localparam [9:0] HOOK_RIGHT  = 10'd370;
localparam [9:0] YACHT_HOOK_LEFT  = 10'd240;
localparam [9:0] YACHT_HOOK_RIGHT = 10'd394;
// Final-tier yacht extends the steering range into the previously clear corridor.
localparam [9:0] FINAL_YACHT_HOOK_LEFT  = 10'd201;
localparam [9:0] FINAL_YACHT_HOOK_RIGHT = 10'd419;
wire [9:0] hook_left_limit;
wire [9:0] hook_right_limit;
localparam [10:0] HOOK_TOP       = 11'd125;
localparam [10:0] HOOK_BOTTOM    = 11'd425;
localparam [10:0] DEEP_HOOK_BOTTOM = 11'd905;
localparam [10:0] THIRD_HOOK_BOTTOM = 11'd1385;
localparam [9:0] CAMERA_SCROLL_MAX_DEEP = 10'd480;
localparam [9:0] CAMERA_SCROLL_MAX_THIRD = 10'd960;
localparam [16:0] DEEP_UNLOCK_SCORE = 17'd4000;
localparam [16:0] THIRD_UNLOCK_SCORE = 17'd6000;
localparam [16:0] MAX_POINTS = 17'd65000;

// All scene coordinates are WORLD coordinates (0..1439 vertically).
// Camera moves only during hook travel below the original 425-pixel limit.
reg [9:0] camera_y;
reg deep_unlocked;
reg third_unlocked;
assign hook_left_limit = third_unlocked ? FINAL_YACHT_HOOK_LEFT :
                         deep_unlocked  ? YACHT_HOOK_LEFT : HOOK_LEFT;
assign hook_right_limit = third_unlocked ? FINAL_YACHT_HOOK_RIGHT :
                          deep_unlocked  ? YACHT_HOOK_RIGHT : HOOK_RIGHT;
wire [10:0] hook_bottom_limit;
wire [10:0] world_pixel_y;
wire [9:0] camera_scroll_limit;
assign hook_bottom_limit = third_unlocked ? THIRD_HOOK_BOTTOM :
                           deep_unlocked  ? DEEP_HOOK_BOTTOM  : HOOK_BOTTOM;
assign camera_scroll_limit = third_unlocked ? CAMERA_SCROLL_MAX_THIRD :
                             deep_unlocked  ? CAMERA_SCROLL_MAX_DEEP  : 10'd0;
// Extend to 11 bits before addition: max world pixel is 1439.
assign world_pixel_y = {1'b0, v_count} + {1'b0, camera_y};

// Synchronize asynchronous DE1-SoC buttons to the 50 MHz clock.
// Two sticky requests avoid missed presses at the hook endpoints.
reg [1:0] raise_sync, lower_sync;
wire raise_pressed, lower_pressed;
reg raise_pending, lower_pending;
assign raise_pressed = !raise_sync[1];
assign lower_pressed = !lower_sync[1];
always @(posedge CLOCK_50 or negedge reset_n) begin
    if (!reset_n) begin
        raise_sync <= 2'b11;
        lower_sync <= 2'b11;
    end else begin
        raise_sync <= {raise_sync[0], raise_button_n};
        lower_sync <= {lower_sync[0], lower_button_n};
    end
end


wire signed [10:0] hook_x_signed;
assign hook_x_signed = $signed({1'b0, hook_x});

wire reeling;
assign reeling = (game_state == GAME_REELING);

// A collision is acted upon only once during continuous contact.
reg bomb_contact_latched;

// Each fish can be attached and can be unavailable (delivered OR lost).
wire collision1, collision2, collision3, collision4, collision5, collision6, collision7, collision8;
wire collision9, collision10, collision11, collision12;
reg fish1_caught, fish2_caught, fish3_caught, fish4_caught, fish5_caught, fish6_caught, fish7_caught, fish8_caught;
reg fish9_caught, fish10_caught, fish11_caught, fish12_caught;
reg fish1_delivered, fish2_delivered, fish3_delivered, fish4_delivered, fish5_delivered, fish6_delivered, fish7_delivered, fish8_delivered;
reg fish9_delivered, fish10_delivered, fish11_delivered, fish12_delivered;

// Starfish behaves like an independent ninth catchable creature.
// A delivered flag also marks a starfish lost to the bomb until the next cast.
reg star_caught, star_delivered;
wire star_collision;
wire [9:0] star_x, star_y;
wire [9:0] star_draw_x;
wire [10:0] star_draw_y;
wire star_shape_pixel, star_pixel;

// Unique treasure chest: collecting it at the surface wins the game once.
// World collision and VGA drawing use the same ground position.
localparam [9:0] TREASURE_X = 10'd296;
localparam [10:0] TREASURE_Y = 11'd1348;
reg treasure_caught;
reg treasure_claimed;
reg win_key_armed;  // require release + fresh KEY[1] press to dismiss
wire treasure_collision;
wire treasure_pixel;
wire [7:0] treasure_r, treasure_g, treasure_b;
assign treasure_collision = third_unlocked && !treasure_claimed && !treasure_caught &&
    (hook_x < TREASURE_X + 10'd48) &&
    (hook_x + 10'd15 > TREASURE_X) &&
    (hook_y < TREASURE_Y + 11'd34) &&
    (hook_y + 11'd15 > TREASURE_Y);

// The yacht and win screen are visual modules controlled by the central FSM.
wire third_yacht_pixel, win_screen_pixel;
wire [7:0] third_yacht_r, third_yacht_g, third_yacht_b;
wire [7:0] win_r, win_g, win_b;
wire win_screen_visible;
assign win_screen_visible = (game_state == GAME_WIN) ||
                            (game_state == GAME_WIN_RELEASE);


// Swimming positions are generated by eight reusable fish controllers.
wire signed [10:0] FISH_X, fish2_x, fish3_x, fish4_x, fish5_x, fish6_x, fish7_x, fish8_x;
wire signed [10:0] fish9_x, fish10_x, fish11_x, fish12_x;
localparam [10:0] FISH_Y  = 11'd300;
localparam [10:0] FISH2_Y = 11'd220;
localparam [10:0] FISH3_Y = 11'd380;
localparam [10:0] FISH4_Y = 11'd525;
localparam [10:0] FISH5_Y = 11'd605;
localparam [10:0] FISH6_Y = 11'd685;
localparam [10:0] FISH7_Y = 11'd765;
localparam [10:0] FISH8_Y = 11'd845;
// Third ocean: four new fish, separated from three paired-bomb lanes.
localparam [10:0] FISH9_Y  = 11'd1005;
localparam [10:0] FISH10_Y = 11'd1115;
localparam [10:0] FISH11_Y = 11'd1225;
localparam [10:0] FISH12_Y = 11'd1335;

// When caught, each fish is rotated around the exact same hook-center anchor.
// Renderer orientations are fixed per slot: W, E, N, S, NW, SE, NE, SW.
// Swimming coordinates, fish types, collision detection, rewards, and FSM are unchanged.

// Renderer outputs: color and whether the current pixel is part of a fish.
wire fish1_pixel, fish2_pixel, fish3_pixel, fish4_pixel, fish5_pixel, fish6_pixel, fish7_pixel, fish8_pixel;
wire fish9_pixel, fish10_pixel, fish11_pixel, fish12_pixel;
wire [7:0] fish1_r, fish1_g, fish1_b;
wire [7:0] fish2_r, fish2_g, fish2_b;
wire [7:0] fish3_r, fish3_g, fish3_b;
wire [7:0] fish4_r, fish4_g, fish4_b;
wire [7:0] fish5_r, fish5_g, fish5_b;
wire [7:0] fish6_r, fish6_g, fish6_b;
wire [7:0] fish7_r, fish7_g, fish7_b;
wire [7:0] fish8_r, fish8_g, fish8_b;
wire [7:0] fish9_r, fish9_g, fish9_b;
wire [7:0] fish10_r, fish10_g, fish10_b;
wire [7:0] fish11_r, fish11_g, fish11_b;
wire [7:0] fish12_r, fish12_g, fish12_b;

// Spendable money resets at the deep-ocean purchase; lifetime points do not.
// Both values saturate at 65,000 and are stored in 16-bit registers.
// Addition results stay 17-bit to detect and clamp overflow safely.
reg [15:0] money;
reg [15:0] total_points;
wire [15:0] fish1_value, fish2_value, fish3_value, fish4_value, fish5_value, fish6_value, fish7_value, fish8_value;
wire [15:0] fish9_value, fish10_value, fish11_value, fish12_value;
wire [15:0] catch_value;
wire [16:0] money_after_catch, total_after_catch;
wire [3:0] money_tenthousands, money_thousands, money_hundreds, money_tens, money_ones;
wire tenthousands_on, thousands_on, hundreds_on, tens_on, ones_on;

assign fish1_value = (fish1_type == 2'd2) ? 16'd500 :
                     (fish1_type == 2'd1) ? 16'd250 : 16'd100;
assign fish2_value = (fish2_type == 2'd2) ? 16'd500 :
                     (fish2_type == 2'd1) ? 16'd250 : 16'd100;
assign fish3_value = (fish3_type == 2'd2) ? 16'd500 :
                     (fish3_type == 2'd1) ? 16'd250 : 16'd100;
assign fish4_value = (fish4_type == 2'd2) ? 16'd500 :
                     (fish4_type == 2'd1) ? 16'd250 : 16'd100;
assign fish5_value = (fish5_type == 2'd2) ? 16'd500 :
                     (fish5_type == 2'd1) ? 16'd250 : 16'd100;
assign fish6_value = (fish6_type == 2'd2) ? 16'd500 :
                     (fish6_type == 2'd1) ? 16'd250 : 16'd100;
assign fish7_value = (fish7_type == 2'd2) ? 16'd500 :
                     (fish7_type == 2'd1) ? 16'd250 : 16'd100;
assign fish8_value = (fish8_type == 2'd2) ? 16'd500 :
                     (fish8_type == 2'd1) ? 16'd250 : 16'd100;

assign fish9_value = (fish9_type == 2'd2) ? 16'd500 :
                      (fish9_type == 2'd1) ? 16'd250 : 16'd100;
assign fish10_value = (fish10_type == 2'd2) ? 16'd500 :
                      (fish10_type == 2'd1) ? 16'd250 : 16'd100;
assign fish11_value = (fish11_type == 2'd2) ? 16'd500 :
                      (fish11_type == 2'd1) ? 16'd250 : 16'd100;
assign fish12_value = (fish12_type == 2'd2) ? 16'd500 :
                      (fish12_type == 2'd1) ? 16'd250 : 16'd100;

assign catch_value = (fish1_caught ? fish1_value : 16'd0) +
                     (fish2_caught ? fish2_value : 16'd0) +
                     (fish3_caught ? fish3_value : 16'd0) +
                     (fish4_caught ? fish4_value : 16'd0) +
                     (fish5_caught ? fish5_value : 16'd0) +
                     (fish6_caught ? fish6_value : 16'd0) +
                     (fish7_caught ? fish7_value : 16'd0) +
                     (fish8_caught ? fish8_value : 16'd0) +
                     (fish9_caught ? fish9_value : 16'd0) +
                     (fish10_caught ? fish10_value : 16'd0) +
                     (fish11_caught ? fish11_value : 16'd0) +
                     (fish12_caught ? fish12_value : 16'd0) +
                     (star_caught  ? 16'd150     : 16'd0);
assign money_after_catch = {1'b0, money} + {1'b0, catch_value};
assign total_after_catch = {1'b0, total_points} + {1'b0, catch_value};

// Five decimal digits, including the 10,000s place.
assign money_tenthousands = money / 17'd10000;
assign money_thousands    = (money / 17'd1000) % 17'd10;
assign money_hundreds     = (money / 17'd100) % 17'd10;
assign money_tens         = (money / 17'd10) % 17'd10;
assign money_ones         = money % 17'd10;

// ============================================================================
// THE SINGLE GAMEPLAY STATE REGISTER AND STATE-ACTION BLOCK
// ============================================================================
// All gameplay registers are assigned exclusively in this sequential block.
// Graphics and creature movement modules never modify the FSM's registers.

always @(posedge CLOCK_50 or negedge reset_n) begin
    if (!reset_n) begin
        game_state <= GAME_START;
        hook_x <= HOOK_RIGHT;
        hook_y <= HOOK_BOTTOM;
        camera_y <= 10'd0;
        deep_unlocked <= 1'b0;
        third_unlocked <= 1'b0;
        raise_pending <= 1'b0;
        lower_pending <= 1'b0;
        reel_counter <= 19'd0;
        fish1_caught <= 1'b0;
        fish2_caught <= 1'b0;
        fish3_caught <= 1'b0;
        fish4_caught <= 1'b0;
        fish5_caught <= 1'b0;
        fish6_caught <= 1'b0;
        fish7_caught <= 1'b0;
        fish8_caught <= 1'b0;
        fish9_caught <= 1'b0;
        fish10_caught <= 1'b0;
        fish11_caught <= 1'b0;
        fish12_caught <= 1'b0;
        star_caught <= 1'b0;
        star_delivered <= 1'b0;
        treasure_caught <= 1'b0;
        treasure_claimed <= 1'b0;
        win_key_armed <= 1'b0;
        fish1_delivered <= 1'b0;
        fish2_delivered <= 1'b0;
        fish3_delivered <= 1'b0;
        fish4_delivered <= 1'b0;
        fish5_delivered <= 1'b0;
        fish6_delivered <= 1'b0;
        fish7_delivered <= 1'b0;
        fish8_delivered <= 1'b0;
        fish9_delivered <= 1'b0;
        fish10_delivered <= 1'b0;
        fish11_delivered <= 1'b0;
        fish12_delivered <= 1'b0;
        bomb_contact_latched <= 1'b0;
        money <= 16'd0;
        total_points <= 16'd0;
        lives <= STARTING_LIVES;
        end_screen_counter <= 8'd0;
        scene_reset_pulse <= 1'b0;
    end else begin
        // Re-arm the bomb only after the hook has stopped touching it.
        if (!bomb_collision)
            bomb_contact_latched <= 1'b0;

        // Queue input pressed during an ongoing trip; consume at the endpoint.
        if (game_state == GAME_LOWERING && raise_pressed)
            raise_pending <= 1'b1;
        if ((game_state == GAME_REELING || game_state == GAME_DELIVERY) && lower_pressed)
            lower_pending <= 1'b1;

        case (game_state)
            GAME_START: begin
                reel_counter <= 19'd0;
                raise_pending <= 1'b0;
                lower_pending <= 1'b0;
                if (raise_pressed)
                    game_state <= GAME_START_RELEASE;
            end

            GAME_START_RELEASE: begin
                raise_pending <= 1'b0;
                lower_pending <= 1'b0;
                if (!raise_pressed)
                    game_state <= GAME_READY;
            end

            GAME_READY: begin
                // On level 3 only, steer at the seafloor to line up with
                // the central chest before raising the hook again.
                if (raise_pressed || raise_pending) begin
                    raise_pending <= 1'b0;
                    reel_counter <= 19'd0;
                    game_state <= GAME_REELING;
                    bomb_contact_latched <= 1'b0;
                end else if (third_unlocked &&
                             ((!left_button_n && right_button_n) ||
                              (!right_button_n && left_button_n))) begin
                    if (reel_counter == HOOK_MOVE_TICKS) begin
                        reel_counter <= 19'd0;
                        if (!left_button_n && right_button_n &&
                            hook_x > hook_left_limit)
                            hook_x <= hook_x - 10'd1;
                        else if (!right_button_n && left_button_n &&
                                 hook_x < hook_right_limit)
                            hook_x <= hook_x + 10'd1;
                    end else
                        reel_counter <= reel_counter + 19'd1;
                end else
                    reel_counter <= 19'd0;
            end

            GAME_REELING: begin
                // Bomb has priority over catching fish and hook movement.
                // Its pulse starts the explosion while these caught flags clear.
                if (bomb_hit) begin
                    bomb_contact_latched <= 1'b1;
                    if (fish1_caught) begin
                        fish1_caught <= 1'b0;
                        fish1_delivered <= 1'b1;
                    end
                    if (fish2_caught) begin
                        fish2_caught <= 1'b0;
                        fish2_delivered <= 1'b1;
                    end
                    if (fish3_caught) begin
                        fish3_caught <= 1'b0;
                        fish3_delivered <= 1'b1;
                    end
                    if (fish4_caught) begin
                        fish4_caught <= 1'b0;
                        fish4_delivered <= 1'b1;
                    end
                    if (fish5_caught) begin
                        fish5_caught <= 1'b0;
                        fish5_delivered <= 1'b1;
                    end
                    if (fish6_caught) begin
                        fish6_caught <= 1'b0;
                        fish6_delivered <= 1'b1;
                    end
                    if (fish7_caught) begin
                        fish7_caught <= 1'b0;
                        fish7_delivered <= 1'b1;
                    end
                    if (fish8_caught) begin
                        fish8_caught <= 1'b0;
                        fish8_delivered <= 1'b1;
                    end
                    if (fish9_caught) begin
                        fish9_caught <= 1'b0;
                        fish9_delivered <= 1'b1;
                    end
                    if (fish10_caught) begin
                        fish10_caught <= 1'b0;
                        fish10_delivered <= 1'b1;
                    end
                    if (fish11_caught) begin
                        fish11_caught <= 1'b0;
                        fish11_delivered <= 1'b1;
                    end
                    if (fish12_caught) begin
                        fish12_caught <= 1'b0;
                        fish12_delivered <= 1'b1;
                    end
                    if (star_caught) begin
                        star_caught <= 1'b0;
                        star_delivered <= 1'b1;
                    end
                    // Bombs knock loose an attached chest; it can be retried.
                    treasure_caught <= 1'b0;

                    // One life is lost per *new* bomb contact, even with
                    // no fish attached. The contact latch prevents repeats.
                    if (lives != 2'd0)
                        lives <= lives - 2'd1;

                    if (lives == 2'd1) begin
                        // Final collision: allow the explosion to finish
                        // before showing the GAME OVER screen.
                        game_state <= GAME_LAST_BLAST;
                        end_screen_counter <= 8'd0;
                    end else begin
                        game_state <= GAME_BOMB_HIT;
                    end
                end else begin
                    // All twelve fish are independently catchable on ascent (slots 9..12 only after third unlock).
                    if (collision1 && !fish1_caught && !fish1_delivered)
                        fish1_caught <= 1'b1;
                    if (collision2 && !fish2_caught && !fish2_delivered)
                        fish2_caught <= 1'b1;
                    if (collision3 && !fish3_caught && !fish3_delivered)
                        fish3_caught <= 1'b1;
                    if (deep_unlocked && collision4 && !fish4_caught && !fish4_delivered)
                        fish4_caught <= 1'b1;
                    if (deep_unlocked && collision5 && !fish5_caught && !fish5_delivered)
                        fish5_caught <= 1'b1;
                    if (deep_unlocked && collision6 && !fish6_caught && !fish6_delivered)
                        fish6_caught <= 1'b1;
                    if (deep_unlocked && collision7 && !fish7_caught && !fish7_delivered)
                        fish7_caught <= 1'b1;
                    if (deep_unlocked && collision8 && !fish8_caught && !fish8_delivered)
                        fish8_caught <= 1'b1;
                    if (third_unlocked && collision9 && !fish9_caught && !fish9_delivered)
                        fish9_caught <= 1'b1;
                    if (third_unlocked && collision10 && !fish10_caught && !fish10_delivered)
                        fish10_caught <= 1'b1;
                    if (third_unlocked && collision11 && !fish11_caught && !fish11_delivered)
                        fish11_caught <= 1'b1;
                    if (third_unlocked && collision12 && !fish12_caught && !fish12_delivered)
                        fish12_caught <= 1'b1;
                    // Starfish can only be caught during upward reeling.
                    if (star_collision && !star_caught && !star_delivered)
                        star_caught <= 1'b1;
                    if (treasure_collision)
                        treasure_caught <= 1'b1;

                    if (reel_counter == HOOK_MOVE_TICKS) begin
                        reel_counter <= 19'd0;

                        // Reel toward the original boat location (world Y = 125).
                        if (hook_y > HOOK_TOP + 11'd1) begin
                            hook_y <= hook_y - 11'd1;
                            // In the deep section the camera tracks the hook
                            // back toward the surface, moving all scenery DOWN.
                            if (camera_y != 10'd0 && hook_y > HOOK_BOTTOM)
                                camera_y <= camera_y - 10'd1;

                            // Steer left/right only while reeling. Both held = no turn.
                            if (!left_button_n && right_button_n) begin
                                if (hook_x > hook_left_limit)
                                    hook_x <= hook_x - 10'd1;
                            end else if (!right_button_n && left_button_n) begin
                                if (hook_x < hook_right_limit)
                                    hook_x <= hook_x + 10'd1;
                            end
                        end else begin
                            hook_y <= HOOK_TOP;
                            game_state <= GAME_DELIVERY;
                        end
                    end else begin
                        reel_counter <= reel_counter + 19'd1;
                    end
                end
            end

            GAME_BOMB_HIT: begin
                // One clock in this state. Explosion animation is cosmetic and
                // runs independently while the hook continues its reel cycle.
                hook_y <= HOOK_TOP;
					 camera_y <= 10'd0;
					 game_state <= GAME_READY;
            end

            GAME_WIN: begin
                // The player can admire the screen as long as they like.
                // A new KEY[1] press dismisses it without resetting score.
                reel_counter <= 19'd0;
                raise_pending <= 1'b0;
                lower_pending <= 1'b0;
                // Ignore KEY[1] if held from the original reel.
                if (!raise_pressed)
                    win_key_armed <= 1'b1;
                else if (win_key_armed) begin
                    win_key_armed <= 1'b0;
                    game_state <= GAME_WIN_RELEASE;
                end
            end

            GAME_WIN_RELEASE: begin
                raise_pending <= 1'b0;
                lower_pending <= 1'b0;
                if (!raise_pressed)
                    game_state <= GAME_TOP;
            end

            GAME_LAST_BLAST: begin
                // Keep the final explosion visible while the game is frozen.
                // The animation runs independently, advancing on frame_tick.
                if (frame_tick) begin
                    if (end_screen_counter >= FINAL_BLAST_FRAMES - 8'd1) begin
                        end_screen_counter <= 8'd0;
                        game_state <= GAME_OVER;
                    end else begin
                        end_screen_counter <= end_screen_counter + 8'd1;
                    end
                end
            end

            GAME_OVER: begin
                // Show the full-screen GAME OVER message for about 3 seconds.
                if (frame_tick) begin
                    if (end_screen_counter >= GAME_OVER_FRAMES - 8'd1) begin
                        end_screen_counter <= 8'd0;
                        game_state <= GAME_RESTART;
                        scene_reset_pulse <= 1'b1;
                    end else begin
                        end_screen_counter <= end_screen_counter + 8'd1;
                    end
                end
            end

            GAME_RESTART: begin
                // One-clock game reset; scene_reset_n also resets the fish,
                // starfish, bomb, randomizers and explosion without disrupting VGA.
                scene_reset_pulse <= 1'b0;
                game_state <= GAME_START;
                hook_x <= HOOK_RIGHT;
                hook_y <= HOOK_BOTTOM;
                camera_y <= 10'd0;
                deep_unlocked <= 1'b0;
                third_unlocked <= 1'b0;
                raise_pending <= 1'b0;
                lower_pending <= 1'b0;
                reel_counter <= 19'd0;
                fish1_caught <= 1'b0;
                fish2_caught <= 1'b0;
                fish3_caught <= 1'b0;
                fish4_caught <= 1'b0;
                fish5_caught <= 1'b0;
                fish6_caught <= 1'b0;
                fish7_caught <= 1'b0;
                fish8_caught <= 1'b0;
                fish9_caught <= 1'b0;
                fish10_caught <= 1'b0;
                fish11_caught <= 1'b0;
                fish12_caught <= 1'b0;
                star_caught <= 1'b0;
                star_delivered <= 1'b0;
                treasure_caught <= 1'b0;
                treasure_claimed <= 1'b0;
                win_key_armed <= 1'b0;
                fish1_delivered <= 1'b0;
                fish2_delivered <= 1'b0;
                fish3_delivered <= 1'b0;
                fish4_delivered <= 1'b0;
                fish5_delivered <= 1'b0;
                fish6_delivered <= 1'b0;
                fish7_delivered <= 1'b0;
                fish8_delivered <= 1'b0;
                fish9_delivered <= 1'b0;
                fish10_delivered <= 1'b0;
                fish11_delivered <= 1'b0;
                fish12_delivered <= 1'b0;
                bomb_contact_latched <= 1'b0;
                money <= 16'd0;
                total_points <= 16'd0;
                lives <= STARTING_LIVES;
                end_screen_counter <= 8'd0;
            end

            GAME_DELIVERY: begin
                // Exactly ONE reward event per reel, based only on survivors.
                if (catch_value != 16'd0) begin
                    // Total points include ALL successful catches, even the
                    // 4,000 spent unlocking the deep ocean. Never reset this
                    // register at purchase; only reset it for a new game.
                    if (total_after_catch >= MAX_POINTS)
                        total_points <= MAX_POINTS;
                    else
                        total_points <= total_after_catch;

                    // Preserve the existing purchase rule: spending 4,000
                    // resets the displayed wallet to zero when unlocked.
                    if (!deep_unlocked && money_after_catch >= DEEP_UNLOCK_SCORE) begin
                        deep_unlocked <= 1'b1;
                        money <= 16'd0;
                    end else if (deep_unlocked && !third_unlocked &&
                                 money_after_catch >= THIRD_UNLOCK_SCORE) begin
                        // Second purchase: wallet resets, total_points does not.
                        third_unlocked <= 1'b1;
                        money <= 16'd0;
                    end else if (money_after_catch >= MAX_POINTS) begin
                        money <= MAX_POINTS;
                    end else begin
                        money <= money_after_catch;
                    end
                end
                if (fish1_caught) fish1_delivered <= 1'b1;
                if (fish2_caught) fish2_delivered <= 1'b1;
                if (fish3_caught) fish3_delivered <= 1'b1;
                if (fish4_caught) fish4_delivered <= 1'b1;
                if (fish5_caught) fish5_delivered <= 1'b1;
                if (fish6_caught) fish6_delivered <= 1'b1;
                if (fish7_caught) fish7_delivered <= 1'b1;
                if (fish8_caught) fish8_delivered <= 1'b1;
                if (fish9_caught) fish9_delivered <= 1'b1;
                if (fish10_caught) fish10_delivered <= 1'b1;
                if (fish11_caught) fish11_delivered <= 1'b1;
                if (fish12_caught) fish12_delivered <= 1'b1;
                if (star_caught) star_delivered <= 1'b1;
                star_caught <= 1'b0;
                fish1_caught <= 1'b0;
                fish2_caught <= 1'b0;
                fish3_caught <= 1'b0;
                fish4_caught <= 1'b0;
                fish5_caught <= 1'b0;
                fish6_caught <= 1'b0;
                fish7_caught <= 1'b0;
                fish8_caught <= 1'b0;
                fish9_caught <= 1'b0;
                fish10_caught <= 1'b0;
                fish11_caught <= 1'b0;
                fish12_caught <= 1'b0;
                // Claiming the chest is a one-time victory, not a score reset.
                // Existing fish rewards have already been credited above.
                if (treasure_caught && !treasure_claimed) begin
                    treasure_claimed <= 1'b1;
                    treasure_caught <= 1'b0;
                    win_key_armed <= 1'b0;
                    raise_pending <= 1'b0;
                    lower_pending <= 1'b0;
                    game_state <= GAME_WIN;
                end else
                    game_state <= GAME_TOP;
                reel_counter <= 19'd0;
            end

            GAME_TOP: begin
                if (lower_pressed || lower_pending) begin
                    lower_pending <= 1'b0;
                    game_state <= GAME_LOWERING;
                    reel_counter <= 19'd0;
                end
            end

            GAME_LOWERING: begin
                // Bomb collision and fish collection are disabled in this state.
                if (reel_counter == HOOK_MOVE_TICKS) begin
                    reel_counter <= 19'd0;
                    if (hook_y < hook_bottom_limit - 11'd1) begin
                        hook_y <= hook_y + 11'd1;
                        // Once below the old seafloor, track the hook so the
                        // background and fish scroll UP through the viewport.
                        if (deep_unlocked && hook_y >= HOOK_BOTTOM &&
                            camera_y < camera_scroll_limit)
                            camera_y <= camera_y + 10'd1;
                    end else begin
                        hook_y <= hook_bottom_limit;
                        camera_y <= camera_scroll_limit;
                        game_state <= GAME_READY;
                        // Lost/delivered fish respawn when the hook is down.
                        fish1_delivered <= 1'b0;
                        fish2_delivered <= 1'b0;
                        fish3_delivered <= 1'b0;
                        fish4_delivered <= 1'b0;
                        fish5_delivered <= 1'b0;
                        fish6_delivered <= 1'b0;
                        fish7_delivered <= 1'b0;
                        fish8_delivered <= 1'b0;
                        fish9_delivered <= 1'b0;
                        fish10_delivered <= 1'b0;
                        fish11_delivered <= 1'b0;
                        fish12_delivered <= 1'b0;
                        star_delivered <= 1'b0;
                    end
                end else begin
                    reel_counter <= reel_counter + 19'd1;
                end
            end

            default: begin
                game_state <= GAME_START;
                reel_counter <= 19'd0;
            end
        endcase
    end
end

// update the pixel coordinates at the falling edge of the generated pixel clock

always @ (posedge CLOCK_50 or negedge reset_n)
begin
	if (!reset_n) begin
		h_count <= 10'd0;
		v_count <= 10'd0;
	end
	
	else if (pixel_clk) begin
	
		// move horizontally across the screen
		if (h_count == 10'd799) begin
			h_count <= 10'd0;
			
			//move to the next vertical line
			if (v_count == 10'd524)
				v_count <= 10'd0;
			else
				v_count <= v_count + 1'b1;
		end
		
		else begin
			h_count <= h_count + 1'b1;
		end
	end
end

// Hook, catches, loss, and money are updated together in the central FSM above.

// ================================================================
// TWELVE INDEPENDENT SPAWN SLOTS (3 SHALLOW + 5 MIDDLE + 4 THIRD)
// Each controller raises spawn_pulse for ONE clock on initialization,
// screen wrap, and return from caught/delivered to swimming.
// Each randomizer stores a stable creature_type until the next pulse.
// Separate nonzero LFSR seeds prevent all slots picking the same type.
// ================================================================
wire frame_tick;
wire fish1_spawn, fish2_spawn, fish3_spawn, fish4_spawn, fish5_spawn, fish6_spawn, fish7_spawn, fish8_spawn;
wire fish9_spawn, fish10_spawn, fish11_spawn, fish12_spawn;
wire [1:0] fish1_type, fish2_type, fish3_type, fish4_type, fish5_type, fish6_type, fish7_type, fish8_type;
wire [1:0] fish9_type, fish10_type, fish11_type, fish12_type;
wire deep_scene_reset_n;
assign deep_scene_reset_n = scene_reset_n && deep_unlocked;
wire third_scene_reset_n;
assign third_scene_reset_n = scene_reset_n && third_unlocked;

fish_controller #(.START_X(-11'sd50)) fish1_movement (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .pause_fish(fish1_caught || fish1_delivered),
    .creature_type(fish1_type),
    .fish_x(FISH_X), .spawn_pulse(fish1_spawn)
);
fish_controller #(.START_X(-11'sd220)) fish2_movement (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .pause_fish(fish2_caught || fish2_delivered),
    .creature_type(fish2_type),
    .fish_x(fish2_x), .spawn_pulse(fish2_spawn)
);
fish_controller #(.START_X(-11'sd400)) fish3_movement (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .pause_fish(fish3_caught || fish3_delivered),
    .creature_type(fish3_type),
    .fish_x(fish3_x), .spawn_pulse(fish3_spawn)
);
fish_controller #(.START_X(-11'sd50)) fish4_movement (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .pause_fish(fish4_caught || fish4_delivered),
    .creature_type(fish4_type),
    .fish_x(fish4_x), .spawn_pulse(fish4_spawn)
);
fish_controller #(.START_X(-11'sd160)) fish5_movement (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .pause_fish(fish5_caught || fish5_delivered),
    .creature_type(fish5_type),
    .fish_x(fish5_x), .spawn_pulse(fish5_spawn)
);
fish_controller #(.START_X(-11'sd270)) fish6_movement (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .pause_fish(fish6_caught || fish6_delivered),
    .creature_type(fish6_type),
    .fish_x(fish6_x), .spawn_pulse(fish6_spawn)
);
fish_controller #(.START_X(-11'sd380)) fish7_movement (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .pause_fish(fish7_caught || fish7_delivered),
    .creature_type(fish7_type),
    .fish_x(fish7_x), .spawn_pulse(fish7_spawn)
);
fish_controller #(.START_X(-11'sd490)) fish8_movement (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .pause_fish(fish8_caught || fish8_delivered),
    .creature_type(fish8_type),
    .fish_x(fish8_x), .spawn_pulse(fish8_spawn)
);
fish_controller #(.START_X(-11'sd80)) fish9_movement (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .pause_fish(fish9_caught || fish9_delivered),
    .creature_type(fish9_type),
    .fish_x(fish9_x), .spawn_pulse(fish9_spawn)
);
fish_controller #(.START_X(-11'sd200)) fish10_movement (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .pause_fish(fish10_caught || fish10_delivered),
    .creature_type(fish10_type),
    .fish_x(fish10_x), .spawn_pulse(fish10_spawn)
);
fish_controller #(.START_X(-11'sd320)) fish11_movement (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .pause_fish(fish11_caught || fish11_delivered),
    .creature_type(fish11_type),
    .fish_x(fish11_x), .spawn_pulse(fish11_spawn)
);
fish_controller #(.START_X(-11'sd440)) fish12_movement (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .pause_fish(fish12_caught || fish12_delivered),
    .creature_type(fish12_type),
    .fish_x(fish12_x), .spawn_pulse(fish12_spawn)
);

creature_randomizer #(.SEED(16'hACE1)) random_fish1 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish1_spawn),
    .creature_type(fish1_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'hBEEF)) random_fish2 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish2_spawn),
    .creature_type(fish2_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'h1D0F)) random_fish3 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish3_spawn),
    .creature_type(fish3_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'hC0DE)) random_fish4 (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish4_spawn),
    .creature_type(fish4_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'h3421)) random_fish5 (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish5_spawn),
    .creature_type(fish5_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'h9A7B)) random_fish6 (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish6_spawn),
    .creature_type(fish6_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'hD34F)) random_fish7 (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish7_spawn),
    .creature_type(fish7_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'h6B29)) random_fish8 (
    .CLOCK_50(CLOCK_50), .reset_n(deep_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish8_spawn),
    .creature_type(fish8_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'hF19B)) random_fish9 (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish9_spawn),
    .creature_type(fish9_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'h704D)) random_fish10 (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish10_spawn),
    .creature_type(fish10_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'h35A7)) random_fish11 (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish11_spawn),
    .creature_type(fish11_type), .spawn_valid()
);
creature_randomizer #(.SEED(16'hD921)) random_fish12 (
    .CLOCK_50(CLOCK_50), .reset_n(third_scene_reset_n),
    .frame_tick(frame_tick), .spawn_trigger(fish12_spawn),
    .creature_type(fish12_type), .spawn_valid()
);

// Type 0: orange, type 1: cyan, type 2: purple.
wire [7:0] fish1_cr, fish1_cg, fish1_cb;
wire [7:0] fish2_cr, fish2_cg, fish2_cb;
wire [7:0] fish3_cr, fish3_cg, fish3_cb;
wire [7:0] fish4_cr, fish4_cg, fish4_cb;
wire [7:0] fish5_cr, fish5_cg, fish5_cb;
wire [7:0] fish6_cr, fish6_cg, fish6_cb;
wire [7:0] fish7_cr, fish7_cg, fish7_cb;
wire [7:0] fish8_cr, fish8_cg, fish8_cb;
wire [7:0] fish9_cr, fish9_cg, fish9_cb;
wire [7:0] fish10_cr, fish10_cg, fish10_cb;
wire [7:0] fish11_cr, fish11_cg, fish11_cb;
wire [7:0] fish12_cr, fish12_cg, fish12_cb;
assign fish1_cr = (fish1_type == 2'd0) ? 8'd255 :
                  (fish1_type == 2'd1) ? 8'd0   : 8'd180;
assign fish1_cg = (fish1_type == 2'd0) ? 8'd140 :
                  (fish1_type == 2'd1) ? 8'd220 : 8'd100;
assign fish1_cb = (fish1_type == 2'd0) ? 8'd0   :
                  (fish1_type == 2'd1) ? 8'd220 : 8'd255;
assign fish2_cr = (fish2_type == 2'd0) ? 8'd255 :
                  (fish2_type == 2'd1) ? 8'd0   : 8'd180;
assign fish2_cg = (fish2_type == 2'd0) ? 8'd140 :
                  (fish2_type == 2'd1) ? 8'd220 : 8'd100;
assign fish2_cb = (fish2_type == 2'd0) ? 8'd0   :
                  (fish2_type == 2'd1) ? 8'd220 : 8'd255;
assign fish3_cr = (fish3_type == 2'd0) ? 8'd255 :
                  (fish3_type == 2'd1) ? 8'd0   : 8'd180;
assign fish3_cg = (fish3_type == 2'd0) ? 8'd140 :
                  (fish3_type == 2'd1) ? 8'd220 : 8'd100;
assign fish3_cb = (fish3_type == 2'd0) ? 8'd0   :
                  (fish3_type == 2'd1) ? 8'd220 : 8'd255;
assign fish8_cr = (fish8_type == 2'd0) ? 8'd255 :
                  (fish8_type == 2'd1) ? 8'd0   : 8'd180;
assign fish8_cg = (fish8_type == 2'd0) ? 8'd140 :
                  (fish8_type == 2'd1) ? 8'd220 : 8'd100;
assign fish8_cb = (fish8_type == 2'd0) ? 8'd0   :
                  (fish8_type == 2'd1) ? 8'd220 : 8'd255;
assign fish7_cr = (fish7_type == 2'd0) ? 8'd255 :
                  (fish7_type == 2'd1) ? 8'd0   : 8'd180;
assign fish7_cg = (fish7_type == 2'd0) ? 8'd140 :
                  (fish7_type == 2'd1) ? 8'd220 : 8'd100;
assign fish7_cb = (fish7_type == 2'd0) ? 8'd0   :
                  (fish7_type == 2'd1) ? 8'd220 : 8'd255;
assign fish6_cr = (fish6_type == 2'd0) ? 8'd255 :
                  (fish6_type == 2'd1) ? 8'd0   : 8'd180;
assign fish6_cg = (fish6_type == 2'd0) ? 8'd140 :
                  (fish6_type == 2'd1) ? 8'd220 : 8'd100;
assign fish6_cb = (fish6_type == 2'd0) ? 8'd0   :
                  (fish6_type == 2'd1) ? 8'd220 : 8'd255;
assign fish5_cr = (fish5_type == 2'd0) ? 8'd255 :
                  (fish5_type == 2'd1) ? 8'd0   : 8'd180;
assign fish5_cg = (fish5_type == 2'd0) ? 8'd140 :
                  (fish5_type == 2'd1) ? 8'd220 : 8'd100;
assign fish5_cb = (fish5_type == 2'd0) ? 8'd0   :
                  (fish5_type == 2'd1) ? 8'd220 : 8'd255;
assign fish4_cr = (fish4_type == 2'd0) ? 8'd255 :
                  (fish4_type == 2'd1) ? 8'd0   : 8'd180;
assign fish4_cg = (fish4_type == 2'd0) ? 8'd140 :
                  (fish4_type == 2'd1) ? 8'd220 : 8'd100;
assign fish4_cb = (fish4_type == 2'd0) ? 8'd0   :
                  (fish4_type == 2'd1) ? 8'd220 : 8'd255;
						
assign fish9_cr = (fish9_type == 2'd0) ? 8'd255 :
                  (fish9_type == 2'd1) ? 8'd0   : 8'd180;
assign fish9_cg = (fish9_type == 2'd0) ? 8'd140 :
                  (fish9_type == 2'd1) ? 8'd220 : 8'd100;
assign fish9_cb = (fish9_type == 2'd0) ? 8'd0   :
                  (fish9_type == 2'd1) ? 8'd220 : 8'd255;
assign fish10_cr = (fish10_type == 2'd0) ? 8'd255 :
                  (fish10_type == 2'd1) ? 8'd0   : 8'd180;
assign fish10_cg = (fish10_type == 2'd0) ? 8'd140 :
                  (fish10_type == 2'd1) ? 8'd220 : 8'd100;
assign fish10_cb = (fish10_type == 2'd0) ? 8'd0   :
                  (fish10_type == 2'd1) ? 8'd220 : 8'd255;
assign fish11_cr = (fish11_type == 2'd0) ? 8'd255 :
                  (fish11_type == 2'd1) ? 8'd0   : 8'd180;
assign fish11_cg = (fish11_type == 2'd0) ? 8'd140 :
                  (fish11_type == 2'd1) ? 8'd220 : 8'd100;
assign fish11_cb = (fish11_type == 2'd0) ? 8'd0   :
                  (fish11_type == 2'd1) ? 8'd220 : 8'd255;
assign fish12_cr = (fish12_type == 2'd0) ? 8'd255 :
                  (fish12_type == 2'd1) ? 8'd0   : 8'd180;
assign fish12_cg = (fish12_type == 2'd0) ? 8'd140 :
                  (fish12_type == 2'd1) ? 8'd220 : 8'd100;
assign fish12_cb = (fish12_type == 2'd0) ? 8'd0   :
                  (fish12_type == 2'd1) ? 8'd220 : 8'd255;

// Underwater bomb signals

wire [9:0] bomb_x;
wire [10:0] bomb_y;
wire bomb_pixel;
wire [7:0] bomb_r, bomb_g, bomb_b;
wire bomb_collision, original_bomb_collision;
wire bomb_hit;

// Deep bomb indices 2..5: one per lane in middle ocean.
// Final bomb indices 6..11: two per line, non-overlapping X patrols.
wire [9:0] bomb2_x, bomb3_x, bomb4_x, bomb5_x,
           bomb6_x, bomb7_x, bomb8_x, bomb9_x, bomb10_x, bomb11_x;
wire [10:0] bomb2_y, bomb3_y, bomb4_y, bomb5_y,
            bomb6_y, bomb7_y, bomb8_y, bomb9_y, bomb10_y, bomb11_y;
wire [11:2] deep_bomb_pixel_vector;
wire [7:0] deep_bomb_r [2:11];
wire [7:0] deep_bomb_g [2:11];
wire [7:0] deep_bomb_b [2:11];

assign original_bomb_collision =
    (bomb_x < hook_x + 10'd15) &&
    (bomb_x + 10'd32 > hook_x) &&
    (bomb_y < hook_y + 11'd15) &&
    (bomb_y + 11'd32 > hook_y);
assign bomb_collision = original_bomb_collision |
    (|deep_bomb_collision_vector);
wire [11:2] deep_bomb_collision_vector;
// A one-cycle event, rather than a level that stays high during contact.
// This is the ONLY trigger for both fish loss and the visual explosion.
assign bomb_hit = bomb_collision && reeling && !bomb_contact_latched;

//bomb instatiation
underwater_bomb_behavior bomb_movement (
    .CLOCK_50(CLOCK_50),
    .reset_n(scene_reset_n),
    .frame_tick(frame_tick),

    .bomb_x(bomb_x),
    .bomb_y(bomb_y)
);
underwater_bomb_renderer bomb_graphics (
    .pixel_x(h_count),
    .pixel_y(world_pixel_y),

    .bomb_x(bomb_x),
    .bomb_y(bomb_y),

    .hook_hit(original_bomb_collision && reeling),

    .pixel_on(bomb_pixel),
    .pixel_r(bomb_r),
    .pixel_g(bomb_g),
    .pixel_b(bomb_b)
);

deep_water_bomb #(
    .WORLD_Y(11'd510), .START_X(10'd288),
    .X_MIN(10'd215), .X_MAX(10'd420),
    .FRAMES_PER_STEP(3'd3), .START_PHASE(3'd0),
    .START_RIGHT(1'b1)
) deep_bomb2 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(deep_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb2_x), .bomb_y(bomb2_y),
    .collision(deep_bomb_collision_vector[2]),
    .pixel_on(deep_bomb_pixel_vector[2]),
    .pixel_r(deep_bomb_r[2]), .pixel_g(deep_bomb_g[2]),
    .pixel_b(deep_bomb_b[2])
);
deep_water_bomb #(
    .WORLD_Y(11'd615), .START_X(10'd355),
    .X_MIN(10'd215), .X_MAX(10'd420),
    .FRAMES_PER_STEP(3'd1), .START_PHASE(3'd0),
    .START_RIGHT(1'b0)
) deep_bomb3 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(deep_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb3_x), .bomb_y(bomb3_y),
    .collision(deep_bomb_collision_vector[3]),
    .pixel_on(deep_bomb_pixel_vector[3]),
    .pixel_r(deep_bomb_r[3]), .pixel_g(deep_bomb_g[3]),
    .pixel_b(deep_bomb_b[3])
);
deep_water_bomb #(
    .WORLD_Y(11'd720), .START_X(10'd310),
    .X_MIN(10'd215), .X_MAX(10'd420),
    .FRAMES_PER_STEP(3'd3), .START_PHASE(3'd2),
    .START_RIGHT(1'b1)
) deep_bomb4 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(deep_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb4_x), .bomb_y(bomb4_y),
    .collision(deep_bomb_collision_vector[4]),
    .pixel_on(deep_bomb_pixel_vector[4]),
    .pixel_r(deep_bomb_r[4]), .pixel_g(deep_bomb_g[4]),
    .pixel_b(deep_bomb_b[4])
);
deep_water_bomb #(
    .WORLD_Y(11'd825), .START_X(10'd380),
    .X_MIN(10'd215), .X_MAX(10'd420),
    .FRAMES_PER_STEP(3'd1), .START_PHASE(3'd0),
    .START_RIGHT(1'b0)
) deep_bomb5 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(deep_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb5_x), .bomb_y(bomb5_y),
    .collision(deep_bomb_collision_vector[5]),
    .pixel_on(deep_bomb_pixel_vector[5]),
    .pixel_r(deep_bomb_r[5]), .pixel_g(deep_bomb_g[5]),
    .pixel_b(deep_bomb_b[5])
);
deep_water_bomb #(
    .WORLD_Y(11'd1060), .START_X(10'd215),
    .X_MIN(10'd200), .X_MAX(10'd301),
    .FRAMES_PER_STEP(3'd3), .START_PHASE(3'd0),
    .START_RIGHT(1'b1)
) deep_bomb6 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(third_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb6_x), .bomb_y(bomb6_y),
    .collision(deep_bomb_collision_vector[6]),
    .pixel_on(deep_bomb_pixel_vector[6]),
    .pixel_r(deep_bomb_r[6]), .pixel_g(deep_bomb_g[6]),
    .pixel_b(deep_bomb_b[6])
);
deep_water_bomb #(
    .WORLD_Y(11'd1060), .START_X(10'd388),
    .X_MIN(10'd344), .X_MAX(10'd425),
    .FRAMES_PER_STEP(3'd2), .START_PHASE(3'd1),
    .START_RIGHT(1'b0)
) deep_bomb7 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(third_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb7_x), .bomb_y(bomb7_y),
    .collision(deep_bomb_collision_vector[7]),
    .pixel_on(deep_bomb_pixel_vector[7]),
    .pixel_r(deep_bomb_r[7]), .pixel_g(deep_bomb_g[7]),
    .pixel_b(deep_bomb_b[7])
);
deep_water_bomb #(
    .WORLD_Y(11'd1170), .START_X(10'd280),
    .X_MIN(10'd200), .X_MAX(10'd301),
    .FRAMES_PER_STEP(3'd2), .START_PHASE(3'd1),
    .START_RIGHT(1'b0)
) deep_bomb8 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(third_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb8_x), .bomb_y(bomb8_y),
    .collision(deep_bomb_collision_vector[8]),
    .pixel_on(deep_bomb_pixel_vector[8]),
    .pixel_r(deep_bomb_r[8]), .pixel_g(deep_bomb_g[8]),
    .pixel_b(deep_bomb_b[8])
);
deep_water_bomb #(
    .WORLD_Y(11'd1170), .START_X(10'd352),
    .X_MIN(10'd344), .X_MAX(10'd425),
    .FRAMES_PER_STEP(3'd3), .START_PHASE(3'd2),
    .START_RIGHT(1'b1)
) deep_bomb9 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(third_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb9_x), .bomb_y(bomb9_y),
    .collision(deep_bomb_collision_vector[9]),
    .pixel_on(deep_bomb_pixel_vector[9]),
    .pixel_r(deep_bomb_r[9]), .pixel_g(deep_bomb_g[9]),
    .pixel_b(deep_bomb_b[9])
);
deep_water_bomb #(
    .WORLD_Y(11'd1280), .START_X(10'd240),
    .X_MIN(10'd200), .X_MAX(10'd301),
    .FRAMES_PER_STEP(3'd3), .START_PHASE(3'd1),
    .START_RIGHT(1'b1)
) deep_bomb10 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(third_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb10_x), .bomb_y(bomb10_y),
    .collision(deep_bomb_collision_vector[10]),
    .pixel_on(deep_bomb_pixel_vector[10]),
    .pixel_r(deep_bomb_r[10]), .pixel_g(deep_bomb_g[10]),
    .pixel_b(deep_bomb_b[10])
);
deep_water_bomb #(
    .WORLD_Y(11'd1280), .START_X(10'd407),
    .X_MIN(10'd344), .X_MAX(10'd425),
    .FRAMES_PER_STEP(3'd1), .START_PHASE(3'd0),
    .START_RIGHT(1'b0)
) deep_bomb11 (
    .CLOCK_50(CLOCK_50), .reset_n(scene_reset_n),
    .frame_tick(frame_tick), .active(third_unlocked), .reeling(reeling),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .bomb_x(bomb11_x), .bomb_y(bomb11_y),
    .collision(deep_bomb_collision_vector[11]),
    .pixel_on(deep_bomb_pixel_vector[11]),
    .pixel_r(deep_bomb_r[11]), .pixel_g(deep_bomb_g[11]),
    .pixel_b(deep_bomb_b[11])
);

// ============================================================================
// BOMBS: ANIMATION OUTPUT, TRIGGERED BY THE SAME SINGLE-CLOCK bomb_hit EVENT
// ============================================================================
wire explosion_pixel;
wire [7:0] explosion_r, explosion_g, explosion_b;

// Life HUD and full-screen GAME OVER renderer (graphics only).
third_level_yacht_renderer third_yacht_graphics (
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .pixel_on(third_yacht_pixel),
    .pixel_r(third_yacht_r), .pixel_g(third_yacht_g), .pixel_b(third_yacht_b)
);

treasure_chest_renderer chest_graphics (
    .pixel_x(h_count), .pixel_world_y(world_pixel_y),
    .visible(third_unlocked && !treasure_claimed),
    .caught(treasure_caught),
    .hook_x(hook_x), .hook_y(hook_y),
    .pixel_on(treasure_pixel),
    .pixel_r(treasure_r), .pixel_g(treasure_g), .pixel_b(treasure_b)
);

you_win_renderer win_graphics (
    .pixel_x(h_count), .pixel_y(v_count),
    .active(win_screen_visible),
    .pixel_on(win_screen_pixel),
    .pixel_r(win_r), .pixel_g(win_g), .pixel_b(win_b)
);

wire lives_pixel, game_over_pixel, start_screen_pixel;
wire [7:0] start_r, start_g, start_b;
wire start_screen_visible;
assign start_screen_visible = (game_state == GAME_START) ||
                              (game_state == GAME_START_RELEASE);
wire [7:0] lives_r, lives_g, lives_b;
wire [7:0] over_r, over_g, over_b;

lives_hud life_graphics (
    .pixel_x(h_count), .pixel_y(v_count), .lives(lives),
    .pixel_on(lives_pixel),
    .pixel_r(lives_r), .pixel_g(lives_g), .pixel_b(lives_b)
);

game_over_renderer game_over_graphics (
    .pixel_x(h_count), .pixel_y(v_count),
    .active(game_over_visible),
    .frames_elapsed(end_screen_counter),
    .total_score(total_points),
    .pixel_on(game_over_pixel),
    .pixel_r(over_r), .pixel_g(over_g), .pixel_b(over_b)
);

start_screen_renderer start_graphics (
    .pixel_x(h_count), .pixel_y(v_count),
    .active(start_screen_visible),
    .pixel_on(start_screen_pixel),
    .pixel_r(start_r), .pixel_g(start_g), .pixel_b(start_b)
);

// Identify which bomb was struck, then convert its world Y to screen Y.
// Explosion animation is screen-space; fish and obstacle collisions stay WORLD-space.
wire [9:0] explosion_bomb_x;
wire [10:0] explosion_bomb_world_y;
wire [10:0] explosion_bomb_view_y;
assign explosion_bomb_x =
    original_bomb_collision ? bomb_x :
    deep_bomb_collision_vector[2] ? bomb2_x :
    deep_bomb_collision_vector[3] ? bomb3_x :
    deep_bomb_collision_vector[4] ? bomb4_x :
    deep_bomb_collision_vector[5] ? bomb5_x :
    deep_bomb_collision_vector[6] ? bomb6_x :
    deep_bomb_collision_vector[7] ? bomb7_x :
    deep_bomb_collision_vector[8] ? bomb8_x :
    deep_bomb_collision_vector[9] ? bomb9_x :
    deep_bomb_collision_vector[10] ? bomb10_x :
    deep_bomb_collision_vector[11] ? bomb11_x :
    bomb_x;
assign explosion_bomb_world_y =
    original_bomb_collision ? bomb_y :
    deep_bomb_collision_vector[2] ? bomb2_y :
    deep_bomb_collision_vector[3] ? bomb3_y :
    deep_bomb_collision_vector[4] ? bomb4_y :
    deep_bomb_collision_vector[5] ? bomb5_y :
    deep_bomb_collision_vector[6] ? bomb6_y :
    deep_bomb_collision_vector[7] ? bomb7_y :
    deep_bomb_collision_vector[8] ? bomb8_y :
    deep_bomb_collision_vector[9] ? bomb9_y :
    deep_bomb_collision_vector[10] ? bomb10_y :
    deep_bomb_collision_vector[11] ? bomb11_y :
    bomb_y;
assign explosion_bomb_view_y = explosion_bomb_world_y - {1'b0, camera_y};

bomb_explosion explosion_effect (
    .CLOCK_50(CLOCK_50),
    .reset_n(scene_reset_n),
    .frame_tick(frame_tick),
    .bomb_hit(bomb_hit),
    .bomb_x(explosion_bomb_x),
    .bomb_y(explosion_bomb_view_y[9:0]),
    .pixel_x(h_count),
    .pixel_y(v_count),
    .pixel_on(explosion_pixel),
    .pixel_r(explosion_r),
    .pixel_g(explosion_g),
    .pixel_b(explosion_b)
);

// Fish sprite renderers use WORLD pixel Y (viewport scrolling is render-only).
fish_renderer fish1_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(FISH_X), .fish_y(FISH_Y),
    .caught(fish1_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd0),
    .fish_r(fish1_cr), .fish_g(fish1_cg), .fish_b(fish1_cb),
    .visible(!fish1_delivered),
    .pixel_on(fish1_pixel), .pixel_r(fish1_r),
    .pixel_g(fish1_g), .pixel_b(fish1_b)
);
fish_renderer fish2_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish2_x), .fish_y(FISH2_Y),
    .caught(fish2_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd1),
    .fish_r(fish2_cr), .fish_g(fish2_cg), .fish_b(fish2_cb),
    .visible(!fish2_delivered),
    .pixel_on(fish2_pixel), .pixel_r(fish2_r),
    .pixel_g(fish2_g), .pixel_b(fish2_b)
);
fish_renderer fish3_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish3_x), .fish_y(FISH3_Y),
    .caught(fish3_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd2),
    .fish_r(fish3_cr), .fish_g(fish3_cg), .fish_b(fish3_cb),
    .visible(!fish3_delivered),
    .pixel_on(fish3_pixel), .pixel_r(fish3_r),
    .pixel_g(fish3_g), .pixel_b(fish3_b)
);
fish_renderer fish4_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish4_x), .fish_y(FISH4_Y),
    .caught(fish4_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd3),
    .fish_r(fish4_cr), .fish_g(fish4_cg), .fish_b(fish4_cb),
    .visible(deep_unlocked && !fish4_delivered),
    .pixel_on(fish4_pixel), .pixel_r(fish4_r),
    .pixel_g(fish4_g), .pixel_b(fish4_b)
);
fish_renderer fish5_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish5_x), .fish_y(FISH5_Y),
    .caught(fish5_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd4),
    .fish_r(fish5_cr), .fish_g(fish5_cg), .fish_b(fish5_cb),
    .visible(deep_unlocked && !fish5_delivered),
    .pixel_on(fish5_pixel), .pixel_r(fish5_r),
    .pixel_g(fish5_g), .pixel_b(fish5_b)
);
fish_renderer fish6_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish6_x), .fish_y(FISH6_Y),
    .caught(fish6_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd5),
    .fish_r(fish6_cr), .fish_g(fish6_cg), .fish_b(fish6_cb),
    .visible(deep_unlocked && !fish6_delivered),
    .pixel_on(fish6_pixel), .pixel_r(fish6_r),
    .pixel_g(fish6_g), .pixel_b(fish6_b)
);
fish_renderer fish7_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish7_x), .fish_y(FISH7_Y),
    .caught(fish7_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd6),
    .fish_r(fish7_cr), .fish_g(fish7_cg), .fish_b(fish7_cb),
    .visible(deep_unlocked && !fish7_delivered),
    .pixel_on(fish7_pixel), .pixel_r(fish7_r),
    .pixel_g(fish7_g), .pixel_b(fish7_b)
);
fish_renderer fish8_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish8_x), .fish_y(FISH8_Y),
    .caught(fish8_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd7),
    .fish_r(fish8_cr), .fish_g(fish8_cg), .fish_b(fish8_cb),
    .visible(deep_unlocked && !fish8_delivered),
    .pixel_on(fish8_pixel), .pixel_r(fish8_r),
    .pixel_g(fish8_g), .pixel_b(fish8_b)
);

fish_renderer fish9_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish9_x), .fish_y(FISH9_Y),
    .caught(fish9_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd8),
    .fish_r(fish9_cr), .fish_g(fish9_cg), .fish_b(fish9_cb),
    .visible(third_unlocked && !fish9_delivered),
    .pixel_on(fish9_pixel), .pixel_r(fish9_r),
    .pixel_g(fish9_g), .pixel_b(fish9_b)
);
fish_renderer fish10_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish10_x), .fish_y(FISH10_Y),
    .caught(fish10_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd9),
    .fish_r(fish10_cr), .fish_g(fish10_cg), .fish_b(fish10_cb),
    .visible(third_unlocked && !fish10_delivered),
    .pixel_on(fish10_pixel), .pixel_r(fish10_r),
    .pixel_g(fish10_g), .pixel_b(fish10_b)
);
fish_renderer fish11_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish11_x), .fish_y(FISH11_Y),
    .caught(fish11_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd10),
    .fish_r(fish11_cr), .fish_g(fish11_cg), .fish_b(fish11_cb),
    .visible(third_unlocked && !fish11_delivered),
    .pixel_on(fish11_pixel), .pixel_r(fish11_r),
    .pixel_g(fish11_g), .pixel_b(fish11_b)
);
fish_renderer fish12_graphics (
    .pixel_x(h_count), .pixel_y(world_pixel_y),
    .fish_x(fish12_x), .fish_y(FISH12_Y),
    .caught(fish12_caught), .hook_x(hook_x), .hook_y(hook_y), .angle(4'd11),
    .fish_r(fish12_cr), .fish_g(fish12_cg), .fish_b(fish12_cb),
    .visible(third_unlocked && !fish12_delivered),
    .pixel_on(fish12_pixel), .pixel_r(fish12_r),
    .pixel_g(fish12_g), .pixel_b(fish12_b)
);

// STARFISH: one frame tick from existing 800x525 VGA timing.
// Because pixel_clk is high for only one CLOCK_50 cycle, this is a
// single-cycle pulse at approximately 59.52 Hz.
assign frame_tick = pixel_clk && (h_count == 10'd0) && (v_count == 10'd480);

// Pulse at the transition from TOP to LOWERING, including a queued press.
wire star_spawn;
assign star_spawn = (game_state == GAME_TOP) &&
                    (lower_pressed || lower_pending);

// Collision uses original world position, never the attached drawing position.
// The star sprite is 32x32; the hook is 15x15.
assign star_collision =
    (star_x < hook_x + 10'd15) &&
    (star_x + 10'd32 > hook_x) &&
    (star_y < hook_y + 10'd15) &&
    (star_y + 10'd32 > hook_y);

// Align the star sprite center (16,16) with the hook center (7,7).
// All coordinates remain in world space for deep-ocean camera scrolling.
assign star_draw_x = star_caught ? hook_x - 10'd9 : star_x;
assign star_draw_y = star_caught ? hook_y - 11'd9 : {1'b0, star_y};
assign star_pixel = star_shape_pixel && !star_delivered;

starfish_behavior starfish1 (
    .CLOCK_50(CLOCK_50),
    .reset_n(scene_reset_n),
    .frame_tick(frame_tick),
    .spawn_trigger(star_spawn),
    .depth_level(2'd3),       // Seafloor; change to 0, 1 or 2 for other bands
    .star_x(star_x),
    .star_y(star_y)
);

starfish_renderer starfish1_graphics (
    .pixel_x(h_count),
    .pixel_y(world_pixel_y),
    .star_x(star_draw_x),
    .star_y(star_draw_y),
    .pixel_on(star_shape_pixel)
);

//VGA SYNCHRONIZATION SIGNALS

// Horizontal sync pulse.

assign VGA_HS = ~((h_count >= 10'd656) && (h_count < 10'd752));

// Vertical sync pulse.
assign VGA_VS = ~((v_count >= 10'd490) && (v_count < 10'd492));

// Only display pixels inside 640 x 480.
wire visible_area;

assign visible_area = (h_count < 10'd640) && (v_count < 10'd480);

// Enable visible display.
assign VGA_BLANK_N = visible_area;

// Keep composite sync inactive.
assign VGA_SYNC_N = 1'b0;



// drawing always block


always @(*) begin

    // Default pixel color: black.
    VGA_R = 8'd0;
    VGA_G = 8'd0;
    VGA_B = 8'd0;

    if (visible_area) begin

        // SKY
        if (world_pixel_y < 11'd130) begin

            VGA_R = 8'd135;
            VGA_G = 8'd206;
            VGA_B = 8'd235;

        end

        // SHALLOW OCEAN (world Y = 130..479)
        else if (world_pixel_y < 11'd480) begin
            VGA_R = 8'd0;
            VGA_G = 8'd105;
            VGA_B = 8'd180;
        end
        // MIDDLE OCEAN: world 480..959.
        else if (world_pixel_y < 11'd960) begin
            VGA_R = 8'd0;
            VGA_G = 8'd77 - ((world_pixel_y - 11'd480) >> 4);
            VGA_B = 8'd155 - ((world_pixel_y - 11'd480) >> 3);
        end
        // THIRD/FINAL OCEAN: world 960..1439, slightly darker blue.
        else begin
            VGA_R = 8'd0;
            VGA_G = 8'd42 - ((world_pixel_y - 11'd960) >> 6);
            VGA_B = 8'd92 - ((world_pixel_y - 11'd960) >> 4);
        end

        // SANDY SEAFLOOR, fixed in WORLD space: a subtly irregular top edge.
        // At maximum camera scroll the last 50px of the screen show sand.
        if (world_pixel_y >= (11'd1382 + {8'd0, h_count[5:3]})) begin
            VGA_R = 8'd166; VGA_G = 8'd143; VGA_B = 8'd93;
            if (((h_count[4:0] == 5'd9) && (world_pixel_y[3:0] == 4'd5)) ||
                ((h_count[4:0] == 5'd24) && (world_pixel_y[4:0] == 5'd19))) begin
                VGA_R = 8'd194; VGA_G = 8'd169; VGA_B = 8'd112;
            end
        end


        
        // Screen-fixed sparse water particles; no side-water tint.
        // They stop at X=201 and X=419; these are NOT hook boundaries.
        if (world_pixel_y >= 11'd130 &&
            (h_count < 10'd201 || h_count > 10'd419)) begin
            if ((h_count[6:0] == 7'd29 && v_count[6:0] == 7'd61) ||
                (h_count[6:0] == 7'd87 && v_count[6:0] == 7'd19) ||
                (world_pixel_y >= 11'd480 &&
                 h_count[6:0] == 7'd112 && v_count[6:0] == 7'd98)) begin
                // Bubbles subtly brighten just the bubble pixels.
                VGA_G = VGA_G + 8'd20;
                VGA_B = VGA_B + 8'd20;
            end
            if ((h_count[6:0] == 7'd54 && v_count[6:0] == 7'd36) ||
                (world_pixel_y >= 11'd480 &&
                 h_count[6:0] == 7'd17 && v_count[6:0] == 7'd105)) begin
                VGA_G = VGA_G + 8'd9;
                VGA_B = VGA_B + 8'd11;
            end
        end

        // ====================================================================
        // BOAT GRAPHICS: UPGRADE AUTOMATICALLY AT THE 4,000-POINT UNLOCK
        // ====================================================================
        // Both boats use WORLD Y coordinates, so they scroll with the scene.
        // The yacht's main hull is 188px wide versus 140px for the original.
        if (!deep_unlocked) begin
            // 5. DRAW THE BOAT
       

            // Main boat hull.
            if ((h_count >= 10'd250 && h_count < 10'd390) &&
                (world_pixel_y >= 11'd112 && world_pixel_y < 11'd130)) begin

                VGA_R = 8'd139;
                VGA_G = 8'd69;
                VGA_B = 8'd19;

            end

            // Middle section of hull.
            else if ((h_count >= 10'd265 && h_count < 10'd375) &&
                     (world_pixel_y >= 11'd130 && world_pixel_y < 11'd142)) begin

                VGA_R = 8'd139;
                VGA_G = 8'd69;
                VGA_B = 8'd19;

            end

            // Bottom section of hull.
            else if ((h_count >= 10'd278 && h_count < 10'd362) &&
                     (world_pixel_y >= 11'd142 && world_pixel_y < 11'd150)) begin

                VGA_R = 8'd139;
                VGA_G = 8'd69;
                VGA_B = 8'd19;

            end


        
            // 6. DRAW THE BOAT CABIN
       

            // Cabin walls.
            if ((h_count >= 10'd285 && h_count < 10'd345) &&
                (world_pixel_y >= 11'd82 && world_pixel_y < 11'd112)) begin

                VGA_R = 8'd245;
                VGA_G = 8'd222;
                VGA_B = 8'd179;

            end

            // Cabin roof.
            if ((h_count >= 10'd280 && h_count < 10'd350) &&
                (world_pixel_y >= 11'd76 && world_pixel_y < 11'd83)) begin

                VGA_R = 8'd100;
                VGA_G = 8'd60;
                VGA_B = 8'd30;

            end


        
            // 7. DRAW CABIN WINDOWS
        

            // Left window.
            if ((h_count >= 10'd295 && h_count < 10'd315) &&
                (world_pixel_y >= 11'd88 && world_pixel_y < 11'd103)) begin

                VGA_R = 8'd30;
                VGA_G = 8'd144;
                VGA_B = 8'd255;

            end

            // Right window.
            if ((h_count >= 10'd320 && h_count < 10'd338) &&
                (world_pixel_y >= 11'd88 && world_pixel_y < 11'd103)) begin

                VGA_R = 8'd30;
                VGA_G = 8'd144;
                VGA_B = 8'd255;

            end
		  
        end else if (!third_unlocked) begin
            // ================================================================
            // UPGRADED YACHT: hull spans X=226..413 (188 pixels)
            // White hull, navy waterline, cabins, blue glass and mast.
            // ================================================================

            // Broad upper white hull / main deck.
            if ((h_count >= 10'd226 && h_count < 10'd414) &&
                (world_pixel_y >= 11'd112 && world_pixel_y < 11'd131)) begin
                VGA_R = 8'd240;
                VGA_G = 8'd243;
                VGA_B = 8'd246;
            end

            // Stepped narrowing underneath the yacht's main hull.
            if ((h_count >= 10'd239 && h_count < 10'd403) &&
                (world_pixel_y >= 11'd131 && world_pixel_y < 11'd142)) begin
                VGA_R = 8'd216;
                VGA_G = 8'd225;
                VGA_B = 8'd233;
            end

            // Deep navy keel below the hull.
            if ((h_count >= 10'd256 && h_count < 10'd390) &&
                (world_pixel_y >= 11'd142 && world_pixel_y < 11'd150)) begin
                VGA_R = 8'd20;
                VGA_G = 8'd47;
                VGA_B = 8'd87;
            end

            // Long dark-blue stripe along the waterline.
            if ((h_count >= 10'd230 && h_count < 10'd410) &&
                (world_pixel_y >= 11'd126 && world_pixel_y < 11'd131)) begin
                VGA_R = 8'd24;
                VGA_G = 8'd70;
                VGA_B = 8'd120;
            end

            // Bright top deck, visibly longer than the old boat.
            if ((h_count >= 10'd234 && h_count < 10'd406) &&
                (world_pixel_y >= 11'd108 && world_pixel_y < 11'd113)) begin
                VGA_R = 8'd250;
                VGA_G = 8'd249;
                VGA_B = 8'd236;
            end

            // Guard rail: horizontal handrail and four upright posts.
            if ((h_count >= 10'd238 && h_count < 10'd402) &&
                (world_pixel_y >= 11'd98 && world_pixel_y < 11'd100)) begin
                VGA_R = 8'd197;
                VGA_G = 8'd211;
                VGA_B = 8'd220;
            end
            if ((world_pixel_y >= 11'd98 && world_pixel_y < 11'd108) &&
                ((h_count >= 10'd242 && h_count < 10'd245) ||
                 (h_count >= 10'd259 && h_count < 10'd262) ||
                 (h_count >= 10'd380 && h_count < 10'd383) ||
                 (h_count >= 10'd398 && h_count < 10'd401))) begin
                VGA_R = 8'd197;
                VGA_G = 8'd211;
                VGA_B = 8'd220;
            end

            // Main yacht cabin, wider than the original boat cabin.
            if ((h_count >= 10'd266 && h_count < 10'd364) &&
                (world_pixel_y >= 11'd81 && world_pixel_y < 11'd109)) begin
                VGA_R = 8'd248;
                VGA_G = 8'd247;
                VGA_B = 8'd233;
            end

            // Roof line on the lower cabin.
            if ((h_count >= 10'd261 && h_count < 10'd369) &&
                (world_pixel_y >= 11'd77 && world_pixel_y < 11'd82)) begin
                VGA_R = 8'd36;
                VGA_G = 8'd67;
                VGA_B = 8'd100;
            end

            // Upper bridge / captain's deck.
            if ((h_count >= 10'd293 && h_count < 10'd350) &&
                (world_pixel_y >= 11'd61 && world_pixel_y < 11'd77)) begin
                VGA_R = 8'd245;
                VGA_G = 8'd245;
                VGA_B = 8'd236;
            end

            // Upper bridge roof.
            if ((h_count >= 10'd289 && h_count < 10'd353) &&
                (world_pixel_y >= 11'd57 && world_pixel_y < 11'd62)) begin
                VGA_R = 8'd35;
                VGA_G = 8'd66;
                VGA_B = 8'd96;
            end

            // Blue tinted panoramic windows in the main cabin.
            if ((world_pixel_y >= 11'd86 && world_pixel_y < 11'd100) &&
                ((h_count >= 10'd274 && h_count < 10'd291) ||
                 (h_count >= 10'd297 && h_count < 10'd314) ||
                 (h_count >= 10'd320 && h_count < 10'd337) ||
                 (h_count >= 10'd343 && h_count < 10'd358))) begin
                VGA_R = 8'd45;
                VGA_G = 8'd139;
                VGA_B = 8'd206;
            end

            // Captain's bridge glass windows.
            if ((world_pixel_y >= 11'd66 && world_pixel_y < 11'd75) &&
                ((h_count >= 10'd300 && h_count < 10'd316) ||
                 (h_count >= 10'd322 && h_count < 10'd341))) begin
                VGA_R = 8'd47;
                VGA_G = 8'd151;
                VGA_B = 8'd215;
            end

            // Antenna mast and small radar bar.
            if ((h_count >= 10'd322 && h_count < 10'd325) &&
                (world_pixel_y >= 11'd39 && world_pixel_y < 11'd57)) begin
                VGA_R = 8'd185;
                VGA_G = 8'd196;
                VGA_B = 8'd202;
            end
            if ((h_count >= 10'd314 && h_count < 10'd334) &&
                (world_pixel_y >= 11'd43 && world_pixel_y < 11'd46)) begin
                VGA_R = 8'd223;
                VGA_G = 8'd229;
                VGA_B = 8'd231;
            end
        end

        // Final-tier yacht replaces the level-2 yacht upon third unlock.
        if (third_unlocked && third_yacht_pixel) begin
            VGA_R = third_yacht_r;
            VGA_G = third_yacht_g;
            VGA_B = third_yacht_b;
        end

          // Uncaught starfish stays behind the swimming fish.
          if (star_pixel && !star_caught) begin
              VGA_R = 8'd255;
              VGA_G = 8'd115;
              VGA_B = 8'd75;
          end
			 
			 //draw underwater bomb
			 if (bomb_pixel) begin
				VGA_R = bomb_r;
				VGA_G = bomb_g;
				VGA_B = bomb_b;
			end

             if (deep_bomb_pixel_vector[2]) begin
                 VGA_R = deep_bomb_r[2];
                 VGA_G = deep_bomb_g[2];
                 VGA_B = deep_bomb_b[2];
             end
             if (deep_bomb_pixel_vector[3]) begin
                 VGA_R = deep_bomb_r[3];
                 VGA_G = deep_bomb_g[3];
                 VGA_B = deep_bomb_b[3];
             end
             if (deep_bomb_pixel_vector[4]) begin
                 VGA_R = deep_bomb_r[4];
                 VGA_G = deep_bomb_g[4];
                 VGA_B = deep_bomb_b[4];
             end
             if (deep_bomb_pixel_vector[5]) begin
                 VGA_R = deep_bomb_r[5];
                 VGA_G = deep_bomb_g[5];
                 VGA_B = deep_bomb_b[5];
             end
             if (deep_bomb_pixel_vector[6]) begin
                 VGA_R = deep_bomb_r[6];
                 VGA_G = deep_bomb_g[6];
                 VGA_B = deep_bomb_b[6];
             end
             if (deep_bomb_pixel_vector[7]) begin
                 VGA_R = deep_bomb_r[7];
                 VGA_G = deep_bomb_g[7];
                 VGA_B = deep_bomb_b[7];
             end
             if (deep_bomb_pixel_vector[8]) begin
                 VGA_R = deep_bomb_r[8];
                 VGA_G = deep_bomb_g[8];
                 VGA_B = deep_bomb_b[8];
             end
             if (deep_bomb_pixel_vector[9]) begin
                 VGA_R = deep_bomb_r[9];
                 VGA_G = deep_bomb_g[9];
                 VGA_B = deep_bomb_b[9];
             end
             if (deep_bomb_pixel_vector[10]) begin
                 VGA_R = deep_bomb_r[10];
                 VGA_G = deep_bomb_g[10];
                 VGA_B = deep_bomb_b[10];
             end
             if (deep_bomb_pixel_vector[11]) begin
                 VGA_R = deep_bomb_r[11];
                 VGA_G = deep_bomb_g[11];
                 VGA_B = deep_bomb_b[11];
             end

          // Draw all twelve fish. Each renderer supplies its own RGB color.
          if (fish1_pixel) begin
              VGA_R = fish1_r;
              VGA_G = fish1_g;
              VGA_B = fish1_b;
          end
          if (fish2_pixel) begin
              VGA_R = fish2_r;
              VGA_G = fish2_g;
              VGA_B = fish2_b;
          end
          if (fish3_pixel) begin
              VGA_R = fish3_r;
              VGA_G = fish3_g;
              VGA_B = fish3_b;
          end
          if (fish4_pixel) begin
              VGA_R = fish4_r;
              VGA_G = fish4_g;
              VGA_B = fish4_b;
          end
          if (fish5_pixel) begin
              VGA_R = fish5_r;
              VGA_G = fish5_g;
              VGA_B = fish5_b;
          end
          if (fish6_pixel) begin
              VGA_R = fish6_r;
              VGA_G = fish6_g;
              VGA_B = fish6_b;
          end
          if (fish7_pixel) begin
              VGA_R = fish7_r;
              VGA_G = fish7_g;
              VGA_B = fish7_b;
          end
          if (fish8_pixel) begin
              VGA_R = fish8_r;
              VGA_G = fish8_g;
              VGA_B = fish8_b;
          end
          if (fish9_pixel) begin
              VGA_R = fish9_r;
              VGA_G = fish9_g;
              VGA_B = fish9_b;
          end
          if (fish10_pixel) begin
              VGA_R = fish10_r;
              VGA_G = fish10_g;
              VGA_B = fish10_b;
          end
          if (fish11_pixel) begin
              VGA_R = fish11_r;
              VGA_G = fish11_g;
              VGA_B = fish11_b;
          end
          if (fish12_pixel) begin
              VGA_R = fish12_r;
              VGA_G = fish12_g;
              VGA_B = fish12_b;
          end

          // Show a caught starfish at the hook center, above fish graphics.
          // The hook itself draws afterward so remains visible.
          if (star_pixel && star_caught) begin
              VGA_R = 8'd255;
              VGA_G = 8'd115;
              VGA_B = 8'd75;
          end

		  //draw the fishing line
		  if ((h_count >= hook_x && h_count < hook_x + 10'd3) &&
            (world_pixel_y >= 11'd125 && world_pixel_y < hook_y)) begin

            VGA_R = 8'd220;
            VGA_G = 8'd220;
            VGA_B = 8'd220;

        end
		  
		  //draw the fishing hook
		  
		  // Main vertical section of the hook.
        if ((h_count >= hook_x && h_count < hook_x + 10'd4) &&
            (world_pixel_y >= hook_y && world_pixel_y < hook_y + 10'd15)) begin

            VGA_R = 8'd190;
            VGA_G = 8'd190;
            VGA_B = 8'd190;

        end

        // Curved bottom section of the hook.
        if ((h_count >= hook_x && h_count < hook_x + 10'd14) &&
            (world_pixel_y >= hook_y + 10'd11 && world_pixel_y < hook_y + 10'd15)) begin

            VGA_R = 8'd190;
            VGA_G = 8'd190;
            VGA_B = 8'd190;

        end

        // Tip of the hook.
        if ((h_count >= hook_x + 10'd11 && h_count < hook_x + 10'd15) &&
            (world_pixel_y >= hook_y + 10'd3 && world_pixel_y < hook_y + 10'd13)) begin

            VGA_R = 8'd190;
            VGA_G = 8'd190;
            VGA_B = 8'd190;

        end
		  
          // Draw the chest above the hook when attached, or on the sand.
          if (treasure_pixel) begin
              VGA_R = treasure_r;
              VGA_G = treasure_g;
              VGA_B = treasure_b;
          end

          // draw money counter
		  if (tenthousands_on || thousands_on || hundreds_on || tens_on || ones_on) begin
				VGA_R = 8'd255;
				VGA_G = 8'd255;
				VGA_B = 8'd0;
			end 
		  


        // Three hearts in the upper-left corner; red = life available.
        if (lives_pixel) begin
            VGA_R = lives_r;
            VGA_G = lives_g;
            VGA_B = lives_b;
        end

        // Explosion overlays the entire playing field.
        if (explosion_pixel) begin
            VGA_R = explosion_r;
            VGA_G = explosion_g;
            VGA_B = explosion_b;
        end

        // Highest-priority overlay during GAME_OVER, then auto-restart.
        if (game_over_pixel) begin
            VGA_R = over_r;
            VGA_G = over_g;
            VGA_B = over_b;
        end

        // Start screen is opaque and has the highest priority.
        if (start_screen_pixel) begin
            VGA_R = start_r;
            VGA_G = start_g;
            VGA_B = start_b;
        end

        // Absolute top overlay once the chest is delivered to the boat.
        if (win_screen_pixel) begin
            VGA_R = win_r;
            VGA_G = win_g;
            VGA_B = win_b;
        end
    end

end

// Check all twelve fish against the same hook position in world coordinates.
// Collision uses the swimming position, never the attached drawing position.
collision_detector fish1_collision (
    .fish_x(FISH_X), .fish_y(FISH_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision1)
);
collision_detector fish2_collision (
    .fish_x(fish2_x), .fish_y(FISH2_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision2)
);
collision_detector fish3_collision (
    .fish_x(fish3_x), .fish_y(FISH3_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision3)
);
collision_detector fish4_collision (
    .fish_x(fish4_x), .fish_y(FISH4_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision4)
);
collision_detector fish5_collision (
    .fish_x(fish5_x), .fish_y(FISH5_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision5)
);
collision_detector fish6_collision (
    .fish_x(fish6_x), .fish_y(FISH6_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision6)
);
collision_detector fish7_collision (
    .fish_x(fish7_x), .fish_y(FISH7_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision7)
);
collision_detector fish8_collision (
    .fish_x(fish8_x), .fish_y(FISH8_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision8)
);

collision_detector fish9_collision (
    .fish_x(fish9_x), .fish_y(FISH9_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision9)
);
collision_detector fish10_collision (
    .fish_x(fish10_x), .fish_y(FISH10_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision10)
);
collision_detector fish11_collision (
    .fish_x(fish11_x), .fish_y(FISH11_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision11)
);
collision_detector fish12_collision (
    .fish_x(fish12_x), .fish_y(FISH12_Y),
    .hook_x(hook_x), .hook_y(hook_y), .collision(collision12)
);

// Five-digit spendable money display at the top right (00000..65000).
vga_digit digit_10000 (
    .digit(money_tenthousands),
    .pixel_x(h_count),
    .pixel_y(v_count),
    .digit_x(10'd510),
    .digit_y(10'd20),
    .pixel_on(tenthousands_on)
);

vga_digit digit_1000 (
    .digit(money_thousands),
    .pixel_x(h_count),
    .pixel_y(v_count),
    .digit_x(10'd530),
    .digit_y(10'd20),
    .pixel_on(thousands_on)
);

vga_digit digit_100 (
    .digit(money_hundreds),
    .pixel_x(h_count),
    .pixel_y(v_count),
    .digit_x(10'd550),
    .digit_y(10'd20),
    .pixel_on(hundreds_on)
);

vga_digit digit_10 (
    .digit(money_tens),
    .pixel_x(h_count),
    .pixel_y(v_count),
    .digit_x(10'd570),
    .digit_y(10'd20),
    .pixel_on(tens_on)
);

vga_digit digit_1 (
    .digit(money_ones),
    .pixel_x(h_count),
    .pixel_y(v_count),
    .digit_x(10'd590),
    .digit_y(10'd20),
    .pixel_on(ones_on)
);

endmodule

			
			
			
