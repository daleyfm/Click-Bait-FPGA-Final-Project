// Weighted creature selection: ~60% common, ~30% uncommon, ~10% rare.
// Each fish slot uses its own distinct nonzero SEED.
module creature_randomizer #(
    parameter [15:0] SEED = 16'hACE1
)(
    input wire CLOCK_50,
    input wire reset_n,
    input wire frame_tick,
    input wire spawn_trigger,
    output reg [1:0] creature_type,
    output reg spawn_valid
);
    reg [15:0] lfsr;
    wire feedback;
    assign feedback = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            lfsr <= SEED;
            creature_type <= 2'd0;
            spawn_valid <= 1'b0;
        end else begin
            spawn_valid <= 1'b0;
            if (frame_tick)
                lfsr <= {lfsr[14:0], feedback};

            // creature_type holds until the next spawn_trigger.
            if (spawn_trigger) begin
                if (lfsr[7:0] < 8'd154)
                    creature_type <= 2'd0; // 154 / 256 = 60.16%
                else if (lfsr[7:0] < 8'd230)
                    creature_type <= 2'd1; // 76 / 256 = 29.69%
                else
                    creature_type <= 2'd2; // 26 / 256 = 10.16%
                spawn_valid <= 1'b1;
            end
        end
    end
endmodule
