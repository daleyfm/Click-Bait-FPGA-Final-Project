module underwater_bomb_behavior (
	input wire CLOCK_50,
	input wire reset_n,
	input wire frame_tick,
	output reg [9:0] bomb_x,
	output wire [10:0] bomb_y
);

localparam [9:0] X_MIN = 10'd215;
localparam [9:0] X_MAX = 10'd420;

assign bomb_y = 11'd270;

reg [1:0] frame_counter;
reg moving_right;

always @ (posedge CLOCK_50 or negedge reset_n)
begin
	if (!reset_n) begin
		bomb_x <= X_MIN;
		frame_counter <= 2'd0;
		moving_right <= 1'b1;
	end
	else if (frame_tick) begin
		if (frame_counter == 2'd2) begin
			frame_counter <= 2'd0;
			if (moving_right) begin
				if(bomb_x < X_MAX)
					bomb_x <= bomb_x + 10'b1;
				else
					moving_right <= 1'b0;
			end
			else begin
                // Reverse at X_MIN without underflowing the boundary.
                if (bomb_x > X_MIN)
                    bomb_x <= bomb_x - 10'd1;
                else
                    moving_right <= 1'b1;
            end
		end
		else begin
			frame_counter <= frame_counter + 2'd1;
		end
	end
end
endmodule		
