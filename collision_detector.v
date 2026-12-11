module collision_detector (
	input signed [10:0] fish_x,
	input [10:0] fish_y,
	input [10:0] hook_y,
    input [9:0] hook_x,
	
	output reg collision
);

localparam signed [10:0] FISH_WIDTH = 11'sd45;
localparam [10:0] FISH_HEIGHT = 11'd24;

wire signed [10:0] HOOK_X;
assign HOOK_X = $signed({1'b0, hook_x});
localparam signed [10:0] HOOK_WIDTH = 11'sd15;
localparam [10:0] HOOK_HEIGHT = 11'd15;

always @(*) begin
	collision = 1'b0;

	// Check horizontal and vertical overlap
   if ((fish_x < HOOK_X + HOOK_WIDTH) && (fish_x + FISH_WIDTH > HOOK_X) && (fish_y < hook_y + HOOK_HEIGHT) && (fish_y + FISH_HEIGHT > hook_y)) begin

		collision = 1'b1;

	end

end

endmodule