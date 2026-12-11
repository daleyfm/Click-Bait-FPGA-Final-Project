// Reusable 45 x 24 fish renderer, with an optional eye-side hook attachment.
// Swimming fish keep their original horizontal sprite.
// When caught, each fish points outward at one of twelve fixed angles.
// Local sprite point (44,12) is always placed at (hook_x+7,hook_y+7).
// All Y positions are WORLD coordinates, independent of camera scrolling.
// Plain Verilog-2001; no pixel buffer, trigonometry, or general multipliers.
module fish_renderer (
    input wire [9:0] pixel_x,
    input wire [10:0] pixel_y,
    input wire signed [10:0] fish_x,
    input wire [10:0] fish_y,
    input wire [7:0] fish_r,
    input wire [7:0] fish_g,
    input wire [7:0] fish_b,
    input wire visible,

    input wire caught,
    input wire [9:0] hook_x,
    input wire [10:0] hook_y,
    input wire [3:0] angle,

    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);
    // Approximate 1/sqrt(2) as 23/32 for diagonal orientations.
    // All operators are constant shifts and add/subtract (FPGA friendly).
    function signed [12:0] diag45;
        input signed [12:0] n;
        begin
            diag45 = (n >>> 1) + (n >>> 2) - (n >>> 4) + (n >>> 5);
        end
    endfunction

    // The physical hook is approximately 15 x 15 pixels.
    wire signed [12:0] rel_x;
    wire signed [12:0] rel_y;
    assign rel_x = $signed({3'b000, pixel_x}) -
                   ($signed({3'b000, hook_x}) + 13'sd7);
    assign rel_y = $signed({2'b00, pixel_y}) -
                   ($signed({2'b00, hook_y}) + 13'sd7);

    // When caught, radial is distance away from the fish's nose towards tail.
    // lateral is perpendicular to radial. The nose (44,12) touches the hook.
    reg signed [12:0] radial;
    reg signed [12:0] lateral;
    reg signed [12:0] local_x;
    reg signed [12:0] local_y;

    always @(*) begin
        radial  = 13'sd0;
        lateral = 13'sd0;

        if (caught) begin
            case (angle)
                3'd0: begin // West
                    radial = -rel_x;
                    lateral = rel_y;
                end
                3'd1: begin // East
                    radial = rel_x;
                    lateral = -rel_y;
                end
                3'd2: begin // North
                    radial = -rel_y;
                    lateral = -rel_x;
                end
                3'd3: begin // South
                    radial = rel_y;
                    lateral = rel_x;
                end
                3'd4: begin // Northwest
                    radial = -diag45(rel_x + rel_y);
                    lateral = diag45(-rel_x + rel_y);
                end
                3'd5: begin // Southeast
                    radial = diag45(rel_x + rel_y);
                    lateral = diag45(rel_x - rel_y);
                end
                3'd6: begin // Northeast
                    radial = diag45(rel_x - rel_y);
                    lateral = -diag45(rel_x + rel_y);
                end
                3'd7: begin // Southwest
                    radial = diag45(-rel_x + rel_y);
                    lateral = diag45(rel_x + rel_y);
                end
                // Four additional distinct directions between existing spokes.
                // cos(30 deg) ~= 7/8; sin(30 deg) = 1/2.
                4'd8: begin  // West-northwest
                    radial  = -(rel_x - (rel_x >>> 3)) - (rel_y >>> 1);
                    lateral = -(rel_x >>> 1) + rel_y - (rel_y >>> 3);
                end
                4'd9: begin  // East-northeast
                    radial  = (rel_x - (rel_x >>> 3)) - (rel_y >>> 1);
                    lateral = -(rel_x >>> 1) - rel_y + (rel_y >>> 3);
                end
                4'd10: begin // West-southwest
                    radial  = -(rel_x - (rel_x >>> 3)) + (rel_y >>> 1);
                    lateral = (rel_x >>> 1) + rel_y - (rel_y >>> 3);
                end
                4'd11: begin // East-southeast
                    radial  = (rel_x - (rel_x >>> 3)) + (rel_y >>> 1);
                    lateral = (rel_x >>> 1) - rel_y + (rel_y >>> 3);
                end
                default: begin
                    radial = -rel_x;
                    lateral = rel_y;
                end
            endcase

            local_x = 13'sd44 - radial;
            local_y = 13'sd12 + lateral;
        end else begin
            // Uncaught fish use exactly their normal left-to-right coordinates.
            local_x = $signed({3'b000, pixel_x}) - fish_x;
            local_y = $signed({2'b00, pixel_y}) -
                      $signed({2'b00, fish_y});
        end

        pixel_on = 1'b0;
        pixel_r  = fish_r;
        pixel_g  = fish_g;
        pixel_b  = fish_b;

        if (visible) begin
            // Main body.
            if ((local_x >= 13'sd10) && (local_x < 13'sd45) &&
                (local_y >= 13'sd4)  && (local_y < 13'sd20))
                pixel_on = 1'b1;

            // Top and bottom fins.
            if ((local_x >= 13'sd17) && (local_x < 13'sd39) &&
                (local_y >= 13'sd0) && (local_y < 13'sd4))
                pixel_on = 1'b1;
            if ((local_x >= 13'sd17) && (local_x < 13'sd39) &&
                (local_y >= 13'sd20) && (local_y < 13'sd24))
                pixel_on = 1'b1;

            // Triangular tail; unchanged sprite geometry.
            if ((local_x >= 13'sd0) && (local_x < 13'sd12) &&
                (local_y >= 13'sd2) && (local_y < 13'sd22)) begin
                if (local_y < 13'sd12) begin
                    if (local_x <= local_y)
                        pixel_on = 1'b1;
                end else begin
                    if (local_x <= (13'sd24 - local_y))
                        pixel_on = 1'b1;
                end
            end

            // Eye on the hook-facing side: preserve black eye at all angles.
            if ((local_x >= 13'sd35) && (local_x < 13'sd39) &&
                (local_y >= 13'sd8) && (local_y < 13'sd12)) begin
                pixel_on = 1'b1;
                pixel_r = 8'd0;
                pixel_g = 8'd0;
                pixel_b = 8'd0;
            end
        end
    end
endmodule
