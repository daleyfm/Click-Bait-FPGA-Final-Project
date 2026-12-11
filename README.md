# Click Bait — FPGA VGA Fishing Game

**A three-tier fishing game implemented in Verilog on the Terasic DE1-SoC (Cyclone V), with 640 × 480 VGA output.**

The player steers a fishing hook, reels in randomly selected fish and starfish, avoids moving underwater bombs, earns points to unlock deeper oceans and larger boats, and ultimately retrieves a treasure chest. The game includes a title screen, health/lives system, Game Over sequence, and victory screen.

> **Course report:** The graded technical report belongs in this repository's **GitHub Wiki**, not as a DOCX or PDF attachment. See the `wiki_pages/` directory for ready-to-publish Markdown. **Those files do not automatically appear in the Wiki just because they are in the repository.**

## Demo

**YouTube demo:** [ADD THE REAL YOUTUBE DEMO URL HERE]

Add photos of the FPGA and VGA gameplay to `media/` and link them from the Wiki.

## Hardware and tools

- Terasic DE1-SoC board with Cyclone V `5CSEMA5F31C6`
- 50 MHz board clock (`CLOCK_50`)
- VGA display and connection
- Intel Quartus Prime Lite 23.1std.1 (version used in the saved project)
- Plain Verilog HDL (`.v` files)

## Controls

| Input | Function |
|---|---|
| `KEY[1]` | Start / raise hook / reel; press again to dismiss victory when prompted |
| `KEY[2]` | Lower hook |
| `KEY[3]` | Steer hook left |
| `KEY[0]` | Steer hook right |
| `SW[8]` | Reset when ON |

The DE1-SoC pushbuttons are active-low. On the final ocean level, horizontal steering is also available at the seafloor so the player can align with the treasure chest.

## Repository structure

```text
click_bait.v                   FPGA top-level and pin-facing inputs/outputs
Verilog2.v                     vga_controller, gameplay FSM, score, VGA scan and compositing
fish_controller.v              Per-fish horizontal movement and respawn pulses
creature_randomizer.v          Per-fish seeded LFSR and weighted fish types
collision_detector.v           Fish/hook rectangle overlap
fish_renderer.v                Procedural fish sprites
starfish_behavior.v            Starfish behavior
starfish_renderer.v            Starfish drawing
underwater_bomb_behavior.v     Original bomb movement
underwater_bomb_renderer.v     Original/deeper bomb drawing
deep_water_bomb.v              Additional underwater bomb movement
bomb_explosion.v               Explosion effects
third_level_yacht_renderer.v   Final-stage yacht
treasure_chest_renderer.v      Chest on seafloor or carried by hook
you_win_renderer.v             Victory display
start_screen_renderer.v        Title screen
game_over_renderer.v           Game-over overlay
lives_hud.v                    Lives display
vga_digit.v                    Pixel-based score digits
click_bait.qpf / click_bait.qsf Quartus project and FPGA pin/source assignments
verify_sources.py              Static design/geometry checks
verify_treasure_integration.py Static treasure-feature checks
reports/                       Saved Quartus reporting snapshots
wiki_pages/                    Markdown pages to transfer into GitHub Wiki
media/                         Add real game screenshots here
```

## Build and run

1. Open `click_bait.qpf` in Quartus Prime Lite.
2. Confirm the device is `5CSEMA5F31C6`, top-level entity is `click_bait`, and all `.v` files listed by `click_bait.qsf` are present.
3. Run **Processing → Start Compilation** (a fresh compilation is recommended).
4. Connect the DE1-SoC board and VGA display; program the newly built `output_files/click_bait.sof` through Quartus Programmer.
5. Reset with `SW[8]`; follow the title-screen prompt to begin.

The repository deliberately excludes bulky Quartus temporary build databases. Quartus regenerates them during compilation.

## Verify source structure

```bash
python verify_sources.py
python verify_treasure_integration.py
```

The included source checks passed **50/50** and **53/53** when this package was prepared. These are *static checks*, not an HDL simulation or timing-closure proof.

## Snapshot results and limitations

The included Quartus fitter report (December 9, 2026) reports successful fit, **5,217 / 32,070 ALMs (16%)**, **1,264 registers**, **0 block RAM bits**, and **2 DSP blocks**. The accompanying timing report has negative setup slack, so **timing closure is not established**. The stored compiled image and reports may not reflect subsequent source changes, including a newer `collision_detector.v`; compile afresh before claiming final implementation metrics. More detail is in the Wiki.

## Sources and attribution

The team should document every borrowed element and any AI assistance as required by the course. See `wiki_pages/Credits-and-Citations.md` for a source-attribution table, reference links, and code line-link examples. This package does not invent authors or claim a source was copied without evidence.

## License

No license has been selected. Add one only if the team agrees on redistribution terms and confirms rights to all incorporated material.
