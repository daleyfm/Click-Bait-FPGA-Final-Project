 module click_bait (
	input CLOCK_50,
	input [3:0] KEY,
    input [9:0] SW,

   output VGA_CLK,
   output VGA_HS,
   output VGA_VS,
   output VGA_BLANK_N,
   output VGA_SYNC_N,

   output [7:0] VGA_R,
   output [7:0] VGA_G,
   output [7:0] VGA_B

);

// Connect the VGA controller to the FPGA.

vga_controller VGA_DISPLAY (

	.CLOCK_50(CLOCK_50),

   // SW[8] is active-high reset, inverted to active-low for the VGA controller.
   .reset_n(~SW[8]),
	.raise_button_n(KEY[1]),
	.lower_button_n(KEY[2]),
    .left_button_n(KEY[3]),
    .right_button_n(KEY[0]),

   .VGA_CLK(VGA_CLK),
   .VGA_HS(VGA_HS),
   .VGA_VS(VGA_VS),

   .VGA_BLANK_N(VGA_BLANK_N),
   .VGA_SYNC_N(VGA_SYNC_N),

   .VGA_R(VGA_R),
   .VGA_G(VGA_G),
   .VGA_B(VGA_B)

);

endmodule