# Setup, Operation, and Reproduction

Return to [[Home|Final Report]].

## Prerequisites

- Terasic DE1-SoC (Cyclone V device `5CSEMA5F31C6`)
- A compatible VGA display and cable
- Intel Quartus Prime Lite, with board/programmer drivers
- Project root files `click_bait.qpf`, `click_bait.qsf`, and all Verilog `.v` source files

## Build procedure

1. Download or clone the main GitHub repository.
2. Open `click_bait.qpf` in Quartus Prime.
3. Verify the **top-level entity** is `click_bait` and device is `5CSEMA5F31C6`.
4. If any source file appears missing, use **Project → Add/Remove Files in Project** to include the `.v` modules referenced by the `.qsf`.
5. Run **Processing → Start Compilation** and review the Messages, Fitter, and Timing Analyzer panels.
6. Save a fresh resource/timing report if results are needed for grading.
7. Connect the board, VGA screen and USB programming interface. Open **Tools → Programmer**, select the detected USB-Blaster hardware and compiled `.sof`, and program the FPGA.
8. Use `SW[8]` to reset, then follow the on-screen start prompt.

## Board inputs

| Input | Action | Note |
|---|---|---|
| `SW[8]` | Reset | Switch ON drives active-low `reset_n` low |
| `KEY[1]` | Start / reel up | Physical pushbutton is active-low |
| `KEY[2]` | Lower hook | Active-low |
| `KEY[3]` | Move left | Active-low |
| `KEY[0]` | Move right | Active-low |

Once the third ocean is unlocked, the player can steer the hook while positioned at the seafloor to align with the treasure.

## Game progression

1. Start at the title screen, then descend or reel the hook through the initial ocean.
2. Catch fish while **reeling upward**, and deliver catches back to the boat.
3. Earn 4,000 spendable points to unlock the next tier (wallet resets).
4. Continue fishing and earn 6,000 further spendable points to unlock tier three (wallet resets again).
5. Avoid bombs: collisions can remove fish/chest carried and consume lives.
6. Align the hook with the treasure at the third ocean's seabed, reel it to the surface, and display the victory screen.
7. Release `KEY[1]` and press again to dismiss victory, or play until Game Over and automatic restart.

## Known limitations

The archived compilation has negative setup slack; a new compile is required to assess the current revision. Button debounce should be evaluated on real hardware. Source is designed for 640 × 480 VGA with many absolute sprite coordinates. Fish "randomness" is a reproducible seeded LFSR sequence, not a hardware true-random generator.
