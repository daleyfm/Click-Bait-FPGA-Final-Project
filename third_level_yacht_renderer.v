// Third-tier super-yacht graphics. Pure combinational pixel renderer.
// Coordinates are in world space so the yacht scrolls with the ocean.
module third_level_yacht_renderer (
    input wire [9:0] pixel_x,
    input wire [10:0] pixel_world_y,
    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);
    always @(*) begin
        pixel_on = 1'b0;
        pixel_r = 8'd0;
        pixel_g = 8'd0;
        pixel_b = 8'd0;

        // 270-pixel long main hull: X=185..454, larger than the level-2 yacht.
        if (pixel_x >= 10'd185 && pixel_x < 10'd455 &&
            pixel_world_y >= 11'd112 && pixel_world_y < 11'd131) begin
            pixel_on = 1'b1;
            pixel_r = 8'd250; pixel_g = 8'd250; pixel_b = 8'd246;
        end
        // Sloped lower hull -- progressively narrower bands.
        if (pixel_x >= 10'd201 && pixel_x < 10'd439 &&
            pixel_world_y >= 11'd131 && pixel_world_y < 11'd141) begin
            pixel_on = 1'b1;
            pixel_r = 8'd226; pixel_g = 8'd237; pixel_b = 8'd242;
        end
        if (pixel_x >= 10'd221 && pixel_x < 10'd419 &&
            pixel_world_y >= 11'd141 && pixel_world_y < 11'd148) begin
            pixel_on = 1'b1;
            pixel_r = 8'd24; pixel_g = 8'd65; pixel_b = 8'd105;
        end
        // Gold stripe / navy waterline makes the upgrade distinct.
        if (pixel_x >= 10'd194 && pixel_x < 10'd446 &&
            pixel_world_y >= 11'd126 && pixel_world_y < 11'd130) begin
            pixel_on = 1'b1;
            pixel_r = 8'd233; pixel_g = 8'd185; pixel_b = 8'd62;
        end
        if (pixel_x >= 10'd199 && pixel_x < 10'd441 &&
            pixel_world_y >= 11'd130 && pixel_world_y < 11'd133) begin
            pixel_on = 1'b1;
            pixel_r = 8'd24; pixel_g = 8'd58; pixel_b = 8'd102;
        end
        // Main deck and long guardrails.
        if (pixel_x >= 10'd195 && pixel_x < 10'd445 &&
            pixel_world_y >= 11'd107 && pixel_world_y < 11'd113) begin
            pixel_on = 1'b1;
            pixel_r = 8'd249; pixel_g = 8'd247; pixel_b = 8'd228;
        end
        if (pixel_x >= 10'd198 && pixel_x < 10'd443 &&
            pixel_world_y >= 11'd95 && pixel_world_y < 11'd98) begin
            pixel_on = 1'b1;
            pixel_r = 8'd194; pixel_g = 8'd216; pixel_b = 8'd226;
        end
        if (pixel_world_y >= 11'd96 && pixel_world_y < 11'd107 &&
           ((pixel_x >= 10'd204 && pixel_x < 10'd207) ||
            (pixel_x >= 10'd225 && pixel_x < 10'd228) ||
            (pixel_x >= 10'd420 && pixel_x < 10'd423) ||
            (pixel_x >= 10'd437 && pixel_x < 10'd440))) begin
            pixel_on = 1'b1;
            pixel_r = 8'd194; pixel_g = 8'd216; pixel_b = 8'd226;
        end
        // Lower panoramic saloon.
        if (pixel_x >= 10'd240 && pixel_x < 10'd402 &&
            pixel_world_y >= 11'd78 && pixel_world_y < 11'd108) begin
            pixel_on = 1'b1;
            pixel_r = 8'd246; pixel_g = 8'd246; pixel_b = 8'd238;
        end
        if (pixel_x >= 10'd235 && pixel_x < 10'd408 &&
            pixel_world_y >= 11'd74 && pixel_world_y < 11'd79) begin
            pixel_on = 1'b1;
            pixel_r = 8'd31; pixel_g = 8'd74; pixel_b = 8'd116;
        end
        // Wide, segmented glass along the saloon.
        if (pixel_world_y >= 11'd84 && pixel_world_y < 11'd101 &&
           ((pixel_x >= 10'd247 && pixel_x < 10'd273) ||
            (pixel_x >= 10'd279 && pixel_x < 10'd305) ||
            (pixel_x >= 10'd311 && pixel_x < 10'd337) ||
            (pixel_x >= 10'd343 && pixel_x < 10'd369) ||
            (pixel_x >= 10'd375 && pixel_x < 10'd395))) begin
            pixel_on = 1'b1;
            pixel_r = 8'd37; pixel_g = 8'd154; pixel_b = 8'd216;
        end
        // Second deck, extended bridge.
        if (pixel_x >= 10'd272 && pixel_x < 10'd374 &&
            pixel_world_y >= 11'd54 && pixel_world_y < 11'd75) begin
            pixel_on = 1'b1;
            pixel_r = 8'd246; pixel_g = 8'd249; pixel_b = 8'd239;
        end
        if (pixel_x >= 10'd267 && pixel_x < 10'd379 &&
            pixel_world_y >= 11'd50 && pixel_world_y < 11'd55) begin
            pixel_on = 1'b1;
            pixel_r = 8'd30; pixel_g = 8'd68; pixel_b = 8'd106;
        end
        if (pixel_world_y >= 11'd60 && pixel_world_y < 11'd72 &&
           ((pixel_x >= 10'd282 && pixel_x < 10'd302) ||
            (pixel_x >= 10'd308 && pixel_x < 10'd328) ||
            (pixel_x >= 10'd334 && pixel_x < 10'd354) ||
            (pixel_x >= 10'd360 && pixel_x < 10'd369))) begin
            pixel_on = 1'b1;
            pixel_r = 8'd53; pixel_g = 8'd165; pixel_b = 8'd226;
        end
        // Third raised observation lounge, mast and radar.
        if (pixel_x >= 10'd306 && pixel_x < 10'd353 &&
            pixel_world_y >= 11'd37 && pixel_world_y < 11'd50) begin
            pixel_on = 1'b1;
            pixel_r = 8'd247; pixel_g = 8'd245; pixel_b = 8'd235;
        end
        if (pixel_x >= 10'd302 && pixel_x < 10'd359 &&
            pixel_world_y >= 11'd33 && pixel_world_y < 11'd38) begin
            pixel_on = 1'b1;
            pixel_r = 8'd26; pixel_g = 8'd68; pixel_b = 8'd103;
        end
        if (pixel_x >= 10'd313 && pixel_x < 10'd347 &&
            pixel_world_y >= 11'd40 && pixel_world_y < 11'd47) begin
            pixel_on = 1'b1;
            pixel_r = 8'd45; pixel_g = 8'd155; pixel_b = 8'd222;
        end
        if (pixel_x >= 10'd328 && pixel_x < 10'd331 &&
            pixel_world_y >= 11'd16 && pixel_world_y < 11'd33) begin
            pixel_on = 1'b1;
            pixel_r = 8'd206; pixel_g = 8'd217; pixel_b = 8'd220;
        end
        if (pixel_x >= 10'd318 && pixel_x < 10'd342 &&
            pixel_world_y >= 11'd20 && pixel_world_y < 11'd23) begin
            pixel_on = 1'b1;
            pixel_r = 8'd234; pixel_g = 8'd193; pixel_b = 8'd68;
        end
    end
endmodule
