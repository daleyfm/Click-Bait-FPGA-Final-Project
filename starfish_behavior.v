// Stationary starfish spawn and gentle bobbing, for 640x480 VGA at 50 MHz.
// All logic uses CLOCK_50 and the game's active-low reset.
module starfish_behavior (
    input wire CLOCK_50,
    input wire reset_n,
    input wire frame_tick,       // one CLOCK_50 cycle per VGA frame
    input wire spawn_trigger,    // one CLOCK_50 cycle on cast/lowering start
    input wire [1:0] depth_level,
    output reg [9:0] star_x,
    output reg [9:0] star_y
);
    reg [15:0] lfsr;
    wire feedback;
    assign feedback = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

    // Uniform choice among 512 safe 32-pixel-wide sprite origins:
    // x = 16..527, so the sprite remains inside x = 0..639.
    wire [9:0] new_x;
    assign new_x = 10'd16 + {1'b0, lfsr[8:0]};

    reg [9:0] new_base_y;
    always @(*) begin
        case (depth_level)
            2'd0: new_base_y = 10'd160 + {6'd0, lfsr[13:10]};
            2'd1: new_base_y = 10'd250 + {6'd0, lfsr[13:10]};
            2'd2: new_base_y = 10'd340 + {6'd0, lfsr[13:10]};
            default: new_base_y = 10'd425 + {6'd0, lfsr[13:10]};
        endcase
    end

    reg [9:0] base_y;
    reg [4:0] bob_timer;
    reg moving_down;

    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            lfsr         <= 16'hACE1;
            star_x       <= 10'd304;
            star_y       <= 10'd425;
            base_y       <= 10'd425;
            bob_timer    <= 5'd0;
            moving_down  <= 1'b1;
        end else begin
            // Only advance randomness once per frame, not 50 million times/sec.
            if (frame_tick)
                lfsr <= {lfsr[14:0], feedback};

            // Spawn takes priority over bobbing.
            if (spawn_trigger) begin
                star_x      <= new_x;
                star_y      <= new_base_y;
                base_y      <= new_base_y;
                bob_timer   <= 5'd0;
                moving_down <= 1'b1;
            end else if (frame_tick) begin
                if (bob_timer == 5'd23) begin
                    bob_timer <= 5'd0;
                    if (moving_down) begin
                        if (star_y < base_y + 10'd3)
                            star_y <= star_y + 10'd1;
                        else begin
                            star_y <= star_y - 10'd1;
                            moving_down <= 1'b0;
                        end
                    end else begin
                        if (star_y > base_y - 10'd3)
                            star_y <= star_y - 10'd1;
                        else begin
                            star_y <= star_y + 10'd1;
                            moving_down <= 1'b1;
                        end
                    end
                end else
                    bob_timer <= bob_timer + 5'd1;
            end
        end
    end
endmodule
