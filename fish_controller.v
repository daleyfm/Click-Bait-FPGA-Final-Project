// Fish movement and respawn notification, compatible with plain Verilog.
// Spawn pulse lasts exactly one CLOCK_50 cycle on startup, off-screen wrap,
// or when an already delivered fish becomes available again.
module fish_controller #(
    parameter signed [10:0] START_X = -11'sd50
)(
    input wire CLOCK_50,
    input wire reset_n,
    input wire pause_fish,
    input wire [1:0] creature_type, // 0 orange, 1 cyan, 2 purple
    output reg signed [10:0] fish_x,
    output reg spawn_pulse
);
    // Speed belongs to the species, NOT the controller slot.
    // At 50 MHz: one pixel per (MOVE_DELAY + 1) clock cycles.
    wire [19:0] move_delay = (creature_type == 2'd2) ? 20'd499999 : // purple: 100 px/s
                             (creature_type == 2'd1) ? 20'd666666 : // cyan: ~75 px/s
                                                       20'd999999;  // orange: 50 px/s

    reg [19:0] move_counter;
    reg started;
    reg was_paused;

    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            fish_x <= START_X;
            move_counter <= 20'd0;
            started <= 1'b0;
            was_paused <= 1'b0;
            spawn_pulse <= 1'b0;
        end else begin
            spawn_pulse <= 1'b0; // one-cycle pulse by default
            was_paused <= pause_fish;
            if (!started) begin
                started <= 1'b1;
                spawn_pulse <= 1'b1; // initial random type
            end

            if (pause_fish) begin
                // Keep previously caught or delivered fish off screen.
                fish_x <= -11'sd50;
                move_counter <= 20'd0;
            end else if (was_paused) begin
                // A delivered fish has just been released for another cast.
                fish_x <= -11'sd50;
                move_counter <= 20'd0;
                spawn_pulse <= 1'b1;
            end else if (move_counter == move_delay) begin
                move_counter <= 20'd0;
                if (fish_x < 11'sd640)
                    fish_x <= fish_x + 11'sd1;
                else begin
                    fish_x <= -11'sd50;
                    spawn_pulse <= 1'b1; // pick new type at the next pass
                end
            end else begin
                move_counter <= move_counter + 1'b1;
            end
        end
    end
endmodule
