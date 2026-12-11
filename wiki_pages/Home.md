# Click Bait: A Verilog Fishing Game for the DE1-SoC FPGA

**Final project technical report**  
**Team members:** [ADD TEAM MEMBERS]  
**Course / term:** [ADD COURSE INFORMATION]  
**Hardware:** Terasic DE1-SoC, Intel Cyclone V 5CSEMA5F31C6  
**Implementation:** Verilog HDL, Intel Quartus Prime Lite, VGA 640 × 480

> **Video demonstration:** [ADD ACTUAL YOUTUBE VIDEO LINK]

## 1. Problem statement and high-level description

The goal of this project was to design a playable fishing game **directly in digital hardware** rather than implement game logic as a conventional program running on a computer processor. The player uses switches and pushbuttons on a DE1-SoC FPGA board to control a hook displayed on a VGA monitor. Fish swim across the ocean, the player catches them while reeling upward, and successfully delivered catches earn in-game money. Additional challenges include moving bombs, a limited number of lives, multiple depth levels, boat upgrades, and a treasure chest that triggers a victory screen.

The design problem involves several systems operating together: precise VGA video timing, real-time player input, sequential gameplay state transitions, object movement, collision detection, randomized creature selection, scoring, and visual rendering. The system must produce a new color for every visible pixel while maintaining consistent gameplay behavior.

### Core objectives

- Display a 640 × 480 VGA game scene using hardware-generated timing and RGB output.
- Let the player move a hook vertically and horizontally using DE1-SoC pushbuttons.
- Generate and move 12 fish with weighted species selection and species-dependent speeds.
- Detect hook/fish, hook/bomb, starfish, and treasure collisions.
- Award points at delivery; unlock deeper oceans at spendable-point thresholds.
- Manage three lives, a Game Over sequence, a title screen, and a victory condition.
- Keep gameplay coordinated through a **centralized finite state machine (FSM)** while allowing supporting movement, randomization and drawing modules to operate independently.

## 2. Background and design considerations

An FPGA implements digital circuits from HDL descriptions. Registers preserve state between clock edges; combinational circuits compute results from current inputs. This project uses both: registers store game state, hook positions, fish positions, scores and flags, while combinational logic compares coordinates and selects pixel colors.

### VGA synchronization

The board supplies a **50 MHz** reference clock. The design toggles `pixel_clk` on every 50 MHz rising edge, giving a **25 MHz** VGA pixel clock. Horizontal and vertical counters produce a nominal 640 × 480 scan:

| Timing component | Horizontal (pixel clocks) | Vertical (lines) |
|---|---:|---:|
| Visible area | 640 | 480 |
| Front porch | 16 | 10 |
| Active-low sync pulse | 96 | 2 |
| Back porch | 48 | 33 |
| **Total** | **800** | **525** |

The actual refresh rate produced by this implementation is `25,000,000 / (800 × 525) ≈ 59.52 Hz`. This is near the traditional 60 Hz VGA mode; it does **not** use the exact standard 25.175 MHz pixel clock. The outputs `VGA_HS` and `VGA_VS` convey synchronization, while `VGA_BLANK_N` identifies the visible pixel region. The counters are clocked by `CLOCK_50`, with `pixel_clk` used as a clock-enable condition, which avoids making the internal scan counters a separately clocked domain.

For background, see the [Terasic DE1-SoC board/manual resources](https://www.terasic.com.tw/cgi-bin/page/archive.pl?CategoryNo=17&Language=English&No=870&PartNo=4) and an [IBM 640 × 480 timing reference](https://www.ibm.com/docs/en/power9/9009-41G?topic=display-supported-resolution-timing-charts). These links are **technical references**, not statements that our source was copied from those sites.

### Finite state machines and hardware rendering

The central FSM coordinates player actions and determines when fish can be collected, when scores are awarded, and when the game changes level or ends. The VGA graphics are drawn using coordinate tests and dedicated renderer modules: **no full-frame image buffer** is stored. In fact, the included Quartus fitter report lists **zero block-memory bits**. Each visible RGB value is calculated based on the current scan coordinate and scene state.

## 3. System architecture and implementation

```mermaid
flowchart TD
    A[DE1-SoC: CLOCK_50, KEY, SW] --> B[click_bait top level]
    B --> C[vga_controller in Verilog2.v]
    C --> D[VGA counters and frame_tick]
    C --> E[Central gameplay FSM]
    D --> F[12 fish controllers and LFSR randomizers]
    D --> G[11 bomb controllers and starfish behavior]
    F --> H[Collision and catch status]
    G --> H
    E --> H
    H --> E
    E --> I[Score, lives, unlock flags, camera]
    D --> J[Sprite and screen renderers]
    F --> J
    G --> J
    I --> J
    J --> K[RGB priority compositing]
    D --> K
    K --> L[VGA RGB, HS, VS, BLANK, CLK]
```

The diagram groups functions by responsibility. These are **not necessarily separate Verilog modules**: the central FSM, timing counters, scoring, camera, and final RGB selection are largely implemented together inside `vga_controller` in `Verilog2.v`. Fish controllers, randomizers, collisions, bombs and many renderers are instantiated modules.

### 3.1 FPGA interface and inputs

`click_bait.v` declares the FPGA's external ports and instantiates `vga_controller`. All inputs enter through this top-level file. The four `KEY` pushbuttons are active-low, and `SW[8]` is inverted to provide `reset_n`.

| Control | Action |
|---|---|
| `KEY[1]` | Start / reel the hook upward |
| `KEY[2]` | Lower the hook |
| `KEY[3]` | Steer left |
| `KEY[0]` | Steer right |
| `SW[8]` | Reset the game |

The raise and lower button signals are registered through synchronizer stages before entering the gameplay logic.

### 3.2 Central gameplay FSM

The central `game_state` register is four bits wide and has **13 declared states**:

`GAME_START`, `GAME_START_RELEASE`, `GAME_READY`, `GAME_REELING`, `GAME_BOMB_HIT`, `GAME_DELIVERY`, `GAME_TOP`, `GAME_LOWERING`, `GAME_LAST_BLAST`, `GAME_OVER`, `GAME_RESTART`, `GAME_WIN`, and `GAME_WIN_RELEASE`.

The major gameplay path is:

```mermaid
stateDiagram-v2
    [*] --> GAME_START
    GAME_START --> GAME_START_RELEASE: start pressed
    GAME_START_RELEASE --> GAME_READY: release start
    GAME_READY --> GAME_REELING: reel button
    GAME_REELING --> GAME_DELIVERY: reach surface
    GAME_REELING --> GAME_BOMB_HIT: bomb collision, lives remain
    GAME_REELING --> GAME_LAST_BLAST: final life lost
    GAME_BOMB_HIT --> GAME_READY: reset hook to top
    GAME_DELIVERY --> GAME_TOP: normal catch delivery
    GAME_DELIVERY --> GAME_WIN: treasure delivered
    GAME_WIN --> GAME_WIN_RELEASE: new key press
    GAME_WIN_RELEASE --> GAME_TOP: release key
    GAME_TOP --> GAME_LOWERING: lower button
    GAME_LOWERING --> GAME_READY: reach depth limit
    GAME_LAST_BLAST --> GAME_OVER: explosion frames expire
    GAME_OVER --> GAME_RESTART: game-over frames expire
    GAME_RESTART --> GAME_START: scene reset
```

**Ownership boundary:** the FSM controls hook motion, caught/delivered flags, treasure status, lives, score, and unlocks. Independently instantiated fish and bomb modules handle their own position updates, but do **not** replace the central gameplay FSM. Hook positions and score are updated by registers on clock edges, while geometric collisions are calculated combinationally.

The hook's vertical/horizontal motion uses a programmable cycle counter, default `HOOK_MOVE_TICKS = 499999`, corresponding to approximately 100 pixels per second at 50 MHz. The FSM allows fish catches during `GAME_REELING`, not during `GAME_LOWERING`. A bomb collision has priority over collecting new fish and removes fish already carried.

### 3.3 Fish movement and randomized species

The game instantiates **12 `fish_controller` modules**, each with its own X position and `spawn_pulse`, plus **12 `creature_randomizer` modules**. Each randomizer uses a 16-bit linear feedback shift register (LFSR) with a distinct nonzero seed. The LFSR advances on `frame_tick`, and a new species is selected when the corresponding fish spawns or respawns. This produces **deterministic pseudorandomness**, not a physical source of randomness.

| Fish type | Selection by 8-bit threshold | Approximate probability | Points | Speed |
|---|---:|---:|---:|---:|
| Common / orange | 154 of 256 | 60.16% | 100 | 50 px/s |
| Uncommon / cyan | 76 of 256 | 29.69% | 250 | ~75 px/s |
| Rare / purple | 26 of 256 | 10.16% | 500 | 100 px/s |

The species determines the movement delay. Fish are moved one pixel after a specified number of 50 MHz clock cycles and wrap from beyond the right boundary back to a negative starting X coordinate. Catching or delivering a fish pauses that controller until the next eligible respawn.

### 3.4 Collision detection and persistent catches

Each fish uses a `collision_detector` instance. The detector checks overlap of two axis-aligned rectangles, approximately **45 × 24 pixels** for a fish and **15 × 15 pixels** for the hook. The output `collision` is a wire/combinational result, while `fishN_caught` is a stored flag in the central FSM. The distinction is essential: the hook will stop overlapping a fish as it rises, but the fish must remain attached until delivery or until it is lost to a bomb. A second `fishN_delivered` flag prevents another catch within the same cast.

The starfish is also catchable and is worth 150 points. Treasure collision is separately evaluated in world coordinates once level three is unlocked. The chest must be delivered at the boat to trigger victory, rather than merely touched.

### 3.5 Ocean depth, camera, and upgrades

The display always shows a **640 × 480 viewport**, but the game world extends vertically over **1,440 pixels** (three 480-pixel sections). To render the scrolling background correctly, the design maps screen Y into world Y:

`world_pixel_y = v_count + camera_y`

The screen position for an object is therefore based on its world position minus `camera_y`. The hook moves in world coordinates. The camera moves as the hook travels into deeper levels, while fish, bombs and environmental objects remain positioned within the shared world coordinate system.

| Level | Unlock rule | Lowest hook Y | Maximum camera Y | Boat steering X range |
|---|---|---:|---:|---:|
| Upper ocean | Initial access | 425 | 0 | 280–370 |
| Deep ocean | Earn 4,000 spendable points | 905 | 480 | 240–394 |
| Third ocean | Earn 6,000 more spendable points after level 2 | 1,385 | 960 | 201–419 |

Unlocks **reset spendable money to zero**, while `total_points` retains points earned across purchases. In the final ocean, the player can steer at the bottom to line up with the treasure chest.

### 3.6 Bombs, lives and victory

The game uses **11 bomb instances**: one original upper-level bomb, four additional bombs in the deep section, and six in the third section. Movement modules advance positions according to their counters and frame-based pacing. A bomb collision during the reel clears caught fish and treasure, triggers an explosion, and reduces the available lives. The starting lives value is three. Losing the last life triggers the final explosion, then Game Over and a full reset.

The treasure is placed near world coordinate **X = 296, Y = 1348**. Catching it during upward reeling sets `treasure_caught`. Delivering it sets `treasure_claimed` and enters `GAME_WIN`. The victory display can be dismissed using a fresh `KEY[1]` press, after which normal fishing may continue. The chest cannot be claimed again during the same game.

### 3.7 Scores and VGA graphics

Two 16-bit registers track `money` and `total_points`, each capped at **65,000**. Score accumulation is performed when a catch is successfully delivered in `GAME_DELIVERY`, instead of on every clock cycle while touching a fish. Wider 17-bit intermediate sums allow safe comparison against the cap.

Renderers generate a per-pixel on/off flag and RGB values for fish, bombs, stars, the yacht, the treasure, menus, and HUD elements. The parent controller combines these outputs using ordered conditions to determine which pixel color wins when drawings overlap. This is synthesized as combinational selection logic, not software graphics calls.

For extension guidance, exact module roles, and examples, see [[Architecture|Detailed Architecture]].

## 4. Implementation results and evaluation

### Saved Quartus compilation report

The repository includes archived reports from an Intel Quartus Prime Lite 23.1std.1 compilation dated **December 9, 2026**:

| Metric | Reported value |
|---|---:|
| Fitter status | Successful |
| FPGA device | 5CSEMA5F31C6 |
| Logic utilization | 5,217 / 32,070 ALMs (16%) |
| Registers (fitter) | 1,264 |
| I/O pins | 44 / 457 (10%) |
| Block RAM bits | 0 |
| DSP blocks | 2 / 87 |
| PLLs | 0 |

**Timing limitation:** The archived TimeQuest report lists negative setup slack, including **−8.910 ns** for one slow 85 °C model. Therefore, **successful fitting does not establish timing closure**. Timing paths should be reviewed and optimized, especially complex arithmetic / rendering selections, and the design must be compiled and analyzed again before final timing claims.

**Revision limitation:** `collision_detector.v` in the supplied ZIP is timestamped after the archived Quartus build. The fitter metrics are evidence for the saved compilation, **not guaranteed measurements of the precise current source revision**.

### Static source checks

Two included Python scripts check expected source integration and coordinate geometry. They passed **50/50** and **53/53** checks when packaging the repository. These checks are **not** HDL functional simulation, hardware testing, or a substitute for Quartus timing analysis.

### Functional demonstration and screenshots

**YouTube demonstration:** [REPLACE WITH ACTUAL YOUTUBE VIDEO LINK]  
**Board and display photographs:** [ADD ACTUAL PHOTOS]  
**Gameplay screenshots:** [ADD START SCREEN, NORMAL FISHING, DEEP OCEAN, THIRD OCEAN, TREASURE, AND VICTORY]

These items must be captured from the actual project hardware and uploaded. We do not present simulated or invented images as hardware results. Suggested demo sequence: show reset/title screen; begin fishing; catch multiple fish; deliver and score; unlock deeper ocean; demonstrate camera scrolling and steering; show bombs and losing a life; unlock third ocean; retrieve chest and show victory; demonstrate game-over/restart behavior.

The performance table, test scenarios and evidence checklist appear on [[Testing-and-Results|Testing and Results]].

## 5. Challenges, improvements and extension opportunities

A key design decision was to consolidate game rules into a single FSM rather than scatter gameplay state across independent controllers. This made it possible to coordinate fish attachment, collision priority, score delivery, life loss and victory through clear state transitions. Additional fish and bombs were incorporated using reusable parameterized modules rather than completely independent copies of control logic.

The world-coordinate camera system enabled deeper oceans without changing the 640 × 480 VGA display mode. The final design also separates spendable money from total accumulated points, so upgrades can cost money without erasing lifetime progress.

Possible future work includes reducing combinational path depth to close timing, adding simulation testbenches for FSM transitions, filtering button bounce, examining LFSR period/statistical properties, and reducing duplicated fish-handling code.

## 6. Conclusion

Click Bait demonstrates how a playable VGA game can be constructed from synchronous sequential logic, combinational collision detection, hardware counters, pseudorandom state machines, and per-pixel rendering. The final source contains 12 fish slots, 11 bombs, three vertically stacked ocean sections, scoring and unlock systems, three lives, and a chest-based victory condition. The project's central FSM coordinates gameplay without storing a full video frame in memory.

The archived implementation fit successfully in the selected Cyclone V device, but negative timing slack remains an important engineering limitation. A fresh compilation and additional systematic testing are necessary for verified timing closure and final hardware metrics.

## 7. References, source credit and code attribution

See [[Credits-and-Citations|Credits and Citations]] for a table of external sources, classmate contributions, third-party borrowed code, and links that identify **exact code lines**. The team must complete authorship details, add source links for genuinely borrowed portions, and disclose any assistance as required by the course. We do not invent original authors or claim a copied snippet without supporting evidence.
