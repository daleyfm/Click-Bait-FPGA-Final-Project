# Detailed Hardware and Gameplay Architecture

Return to [[Home|Final Report]].

## Practical module boundaries

The top-level `click_bait.v` is an interface wrapper, not an independent game engine. `vga_controller` in `Verilog2.v` contains the **central FSM, VGA scan timing, camera, scoring, and RGB compositing**. The other `.v` files implement reusable movement, collision and rendering submodules. This distinction matters when following signals in the Quartus hierarchy.

| File/module | Inputs and outputs | Stored state or pure logic | Responsibility |
|---|---|---|---|
| `click_bait.v` | Board clock, KEY, SW; VGA output | Wrapper wiring | Connect FPGA I/O to `vga_controller` |
| `vga_controller` (`Verilog2.v`) | Clock/buttons; VGA output | Registers and combinational logic | VGA scan, 13-state FSM, camera, catch flags, score, object instantiation, draw priority |
| `fish_controller.v` | Clock, pause, type; `fish_x`, spawn pulse | Registers | Swimming X movement and respawn |
| `creature_randomizer.v` | Clock, `frame_tick`, spawn; type | 16-bit LFSR + type register | Weighted fish selection |
| `collision_detector.v` | Fish/hook coordinates | Combinational | Rectangle overlap |
| `deep_water_bomb.v` | Clock, frame pulse and configuration | Registers | Deep bomb travel |
| `underwater_bomb_behavior.v` | Clock, frame pulse and configuration | Registers | Upper bomb travel |
| `starfish_behavior.v` | Clock, frame pulse, trigger, depth | Registers | Starfish motion and spawn |
| `fish_renderer.v` | Pixel coordinates, fish location, type | Combinational | Draw fish body/tail/eye |
| `treasure_chest_renderer.v` | Pixel coordinates, chest flags | Combinational | Draw seabed or hooked treasure |
| `third_level_yacht_renderer.v` | Pixel coordinates, enable | Combinational | Draw third-stage boat |
| `you_win_renderer.v` | Pixel coordinates, enable | Combinational | Draw victory screen |
| `bomb_explosion.v` | Pixel/frame information and trigger | Sequential + drawing | Explosion animation |
| Other `*_renderer.v` and `vga_digit.v` | Pixel coordinates/state | Mostly combinational | HUD, boats, starfish, menus, bomb art |

## Timing and update rates

`CLOCK_50` is the primary sequential clock. Each rise toggles `pixel_clk`. The VGA scan counters update under `if (pixel_clk)`, and the external port `VGA_CLK` is assigned to `pixel_clk`. For horizontal pixels 0–799 and vertical lines 0–524, a full frame is 420,000 pixel-clock periods, so at 25 MHz the rate is approximately 59.52 frames per second.

`frame_tick` is asserted by the `(h_count == 0) && (v_count == 480) && pixel_clk` condition. This provides a once-per-frame event used by several non-VGA animations and randomizer updates. Fish and hook movement use separate 50 MHz cycle counters to make position increments visible to players rather than occurring every clock.

## Exactly how a fish is caught

1. A `fish_controller` produces a signed `fish_x`; a level-dependent constant supplies `fish_y`. A randomizer produces the fish type.
2. A `collision_detector` continuously compares the current fish and hook rectangles.
3. In `GAME_REELING`, the FSM checks `collisionN && !fishN_caught && !fishN_delivered`. If true, it sets the corresponding `fishN_caught` register.
4. The caught flag persists after the overlap stops. The renderer draws the attached fish around the hook; the fish movement controller is paused.
5. At `GAME_DELIVERY`, caught fish values contribute to a single `catch_value`. This delivery event increments money and lifetime score, sets delivered flags, and clears caught flags.
6. The delivered flags are eventually reset for the next cast, allowing fish to respawn.

The detector is a combinational geometry test; the FSM controls the event and its meaning. For the fish detector the horizontal expression uses signed X positions so fish can begin to the left of the screen (negative X).

```verilog
if ((fish_x < HOOK_X + HOOK_WIDTH) &&
    (fish_x + FISH_WIDTH > HOOK_X) &&
    (fish_y < hook_y + HOOK_HEIGHT) &&
    (fish_y + FISH_HEIGHT > hook_y))
    collision = 1'b1;
```

The snippet above is taken from `collision_detector.v` in this repository. Once the repository is published, use a GitHub file link with `#L...-L...` to highlight these exact source lines.

## Scoring and unlock rules

The game accumulates a 16-bit `catch_value` based on the fish types presently marked caught, plus 150 for a caught starfish. At delivery, the 17-bit widened totals are compared to `MAX_POINTS = 65000`. The two money counters serve different purposes: `money` is spendable and resets on upgrade; `total_points` continues accumulating until a new game. Level two unlocks upon reaching 4,000 spendable points; level three unlocks upon another 6,000 spendable points after level two.

## Camera and world-space geometry

`world_pixel_y = {1'b0, v_count} + {1'b0, camera_y}` provides an 11-bit vertical world coordinate. World objects are tested against this value for drawing, while collision logic uses world object and hook coordinates. Three vertically arranged sections extend through Y=1439; camera offsets can reach 0, 480 or 960 depending on unlocks and hook position.

Because the camera transformation is centralized, adding new objects in the ocean should use world Y positions. A developer should not mix raw `v_count` (screen coordinate) with world-coordinate fish/hook data in the same collision expression.

## VGA pixel precedence

At each visible coordinate the VGA renderer computes background and evaluates multiple sprite `pixel_on` outputs. Later active layers override earlier assigned colors in the combinational RGB selection process. This creates visible layering with no framebuffer. A developer adding another renderer should decide whether it should appear behind fish, above the hook, or above menus, then place it appropriately in the RGB priority order.

## Developer extension guide

- **New fish:** Add fish controller, randomizer, collision detector, renderer, and caught/delivered state; also update the catch-value expression and FSM reset/delivery logic. Model the existing fish 9–12 blocks.
- **New bomb:** Use a parameterized `deep_water_bomb` instance, connect its collision into the aggregate bomb-hit logic, and choose a world Y lane and movement range.
- **New upgrade:** Add a threshold and stored unlock flag in the central FSM, and extend the hook depth/width and camera range selection logic.
- **New sprite:** Build a renderer with `pixel_on` and RGB outputs, then add an entry to the ordered VGA RGB-compositing logic.
- **New video mode:** Recalculate horizontal/vertical timing, pixel clock, and visible-area tests. Many sprite positions are hard-coded for 640 × 480 and would also need revision.

## Recommended tests before refactoring

Use simulations to verify: (1) catch flag persists after the hook leaves a fish, (2) no double reward, (3) collision priority over collecting additional fish, (4) wallet resets while `total_points` does not, (5) camera remains in bounds, (6) every state can progress or intentionally wait, and (7) a held start/win button does not accidentally skip the screen.
