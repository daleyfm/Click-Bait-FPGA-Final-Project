// Seafloor treasure chest: stationary until caught, then suspended below hook.
// Purely visual; gameplay FSM decides when catching/claiming occurs.
module treasure_chest_renderer (
    input wire [9:0] pixel_x,
    input wire [10:0] pixel_world_y,
    input wire visible,
    input wire caught,
    input wire [9:0] hook_x,
    input wire [10:0] hook_y,
    output reg pixel_on,
    output reg [7:0] pixel_r,
    output reg [7:0] pixel_g,
    output reg [7:0] pixel_b
);
    localparam [9:0] CHEST_X = 10'd296; // 48px wide, centered at X=320
    localparam [10:0] CHEST_Y = 11'd1348; // 34px high, rests at the seafloor
    wire [9:0] origin_x;
    wire [10:0] origin_y;
    reg [9:0] dx;
    reg [10:0] dy;
    assign origin_x = caught ? (hook_x - 10'd17) : CHEST_X;
    assign origin_y = caught ? (hook_y + 11'd17) : CHEST_Y;

    always @(*) begin
        pixel_on = 1'b0;
        pixel_r = 8'd0;
        pixel_g = 8'd0;
        pixel_b = 8'd0;
        dx = 10'd0;
        dy = 11'd0;

        if (visible &&
            pixel_x >= origin_x && pixel_x < origin_x + 10'd48 &&
            pixel_world_y >= origin_y && pixel_world_y < origin_y + 11'd34) begin
            dx = pixel_x - origin_x;
            dy = pixel_world_y - origin_y;
            pixel_on = 1'b1;
            // Thick shadow border and wooden chest body.
            pixel_r = 8'd56; pixel_g = 8'd30; pixel_b = 8'd18;
            if (dx >= 10'd2 && dx < 10'd46 && dy >= 11'd3 && dy < 11'd32) begin
                pixel_r = 8'd129; pixel_g = 8'd69; pixel_b = 8'd28;
            end
            // Rounded lid above the body.
            if (dx >= 10'd4 && dx < 10'd44 && dy >= 11'd2 && dy < 11'd13) begin
                pixel_r = 8'd163; pixel_g = 8'd88; pixel_b = 8'd35;
            end
            if (dx >= 10'd7 && dx < 10'd41 && dy >= 11'd4 && dy < 11'd7) begin
                pixel_r = 8'd204; pixel_g = 8'd126; pixel_b = 8'd54;
            end
            // Horizontal golden rim and bottom band.
            if ((dy >= 11'd12 && dy < 11'd16) ||
                (dy >= 11'd29 && dy < 11'd32)) begin
                pixel_r = 8'd239; pixel_g = 8'd185; pixel_b = 8'd56;
            end
            // Two gold hinges.
            if ((dx >= 10'd6 && dx < 10'd10) ||
                (dx >= 10'd38 && dx < 10'd42)) begin
                pixel_r = 8'd232; pixel_g = 8'd177; pixel_b = 8'd48;
            end
            // Lid lock, recognizable even at small VGA resolution.
            if (dx >= 10'd21 && dx < 10'd27 && dy >= 11'd12 && dy < 11'd23) begin
                pixel_r = 8'd255; pixel_g = 8'd218; pixel_b = 8'd85;
            end
            if (dx >= 10'd23 && dx < 10'd25 && dy >= 11'd16 && dy < 11'd20) begin
                pixel_r = 8'd73; pixel_g = 8'd47; pixel_b = 8'd24;
            end
        end
    end
endmodule
