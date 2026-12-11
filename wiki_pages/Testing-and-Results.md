# Testing, Measurements, and Evidence

Return to [[Home|Final Report]].

## Archived synthesis / fitter measurements

Source: `reports/click_bait.fit.summary`, archived from the supplied Quartus project.

| Measurement | Recorded value |
|---|---:|
| Quartus version | 23.1std.1 Lite Edition |
| Date | December 9, 2026 |
| Fitter status | Successful |
| Device | Cyclone V 5CSEMA5F31C6 |
| ALMs used | 5,217 / 32,070 (16%) |
| Registers | 1,264 |
| I/O pins | 44 / 457 (10%) |
| Block memory bits | 0 |
| DSP blocks | 2 / 87 |
| PLLs | 0 |

This is a saved build result, not an assertion that every subsequent source change was recompiled.

## Timing-analysis caveat

Source: `reports/click_bait.sta.summary`. The saved timing analysis reports a worst setup slack of **−8.910 ns** at the slow 85 °C model (`CLOCK_50`), and a different worst value of **−9.207 ns** at slow 0 °C. Negative slack means the modeled timing requirements are not met for those paths. Do not describe the implementation as having passed all timing constraints.

A next engineering step is to inspect the detailed critical paths, reduce large combinational chains and/or pipeline appropriate calculations, rerun Quartus, and save a new report. Care is required because additional registers can change the apparent gameplay latency and VGA pixel alignment.

## Source integration tests

The supplied scripts produced:

```text
$ python verify_sources.py
50/50 static geometry/source checks passed

$ python verify_treasure_integration.py
53/53 static feature/integration checks passed
```

These tests scan source and check structural invariants; they are **not** a substitute for behavioral simulation, actual FPGA demo evidence, or timing closure.

## Hardware demo evidence to collect

| Demo scenario | What an observer should see | Media to upload | Hardware verification |
|---|---|---|---|
| Reset/start screen | Title; game starts only with intended button sequence | `title-screen.jpg` | [ ] Recorded |
| Reel and catch | Hook travels up, fish visibly attach | `level-1.jpg` | [ ] Recorded |
| Delivery and score | Points increase once upon reaching the boat | screenshot/video timestamp | [ ] Recorded |
| Level 2 unlock | Yacht changes; camera scrolls to deep ocean after 4,000 spendable points | `level-2.jpg` | [ ] Recorded |
| Bomb collision | Lost fish and life decrement; explosion shown | video timestamp | [ ] Recorded |
| Level 3 unlock | Third ocean after additional 6,000 spendable points | `level-3.jpg` | [ ] Recorded |
| Treasure/victory | Hook collects and delivers chest; victory screen appears | `win-screen.jpg` | [ ] Recorded |
| Game over | Last life leads to Game Over and restart | video timestamp | [ ] Recorded |
| Physical setup | DE1-SoC, power, VGA cable and monitor | `board-setup.jpg` | [ ] Recorded |

Replace the checkboxes with verified results and note failures or limitations. Only claim demonstrations actually observed.

## Video demonstration

**YouTube link:** [PASTE THE FINAL VIDEO URL HERE]

Recommended structure: 1) show board and monitor, 2) explain the controls, 3) catch and score, 4) show unlocks/scrolling, 5) show bombs/lives, 6) collect and deliver treasure, 7) show code/diagram explaining FSM and VGA timing, 8) summarize resource use and timing limitations.

For images, add real media in the repository's `media/` directory and embed the following with your actual username/repository: 

```markdown
![DE1-SoC game display](https://raw.githubusercontent.com/YOUR_USERNAME/YOUR_REPOSITORY/main/media/level-1.jpg)
```
