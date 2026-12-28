# FPGA-Based Pong Game | VHDL | Intel DE1-SoC

A hardware implementation of the classic Pong game using **VHDL on the Intel DE1-SoC (Cyclone V) FPGA**. The project integrates real-time VGA graphics, game logic, collision detection, scoring, interactive menus and digital audio generation through a modular RTL architecture.

## Key Features

- **Video Generation:** 1920 × 1080 VGA output with a 148.5 MHz pixel clock.
- **Game Engine:** Real-time ball movement, paddle control and collision detection.
- **Scoring System:** Independent score management with a game-over condition at 10 points.
- **Graphics Rendering:** Dedicated VGA timing, graphics generation and rendering logic.
- **Audio System:** Digital audio generation using I2S and the WM8731 audio codec.
- **Interactive Menu:** Game configuration, mode selection, sound settings and gameplay options.
- **Modular RTL:** Separate functional blocks for game control, video processing, scoring and audio interfacing.

## Hardware & Tools

| Component | Specification |
|---|---|
| FPGA Board | Intel DE1-SoC |
| FPGA Family | Cyclone V |
| HDL | VHDL |
| Synthesis | Intel Quartus Prime |
| Simulation | ModelSim |
| Display Interface | VGA |
| Resolution | 1920 × 1080 |
| Pixel Clock | 148.5 MHz |
| Audio Codec | WM8731 |
| Audio Protocol | I2S |

## RTL Architecture

The design is organized into the following functional blocks:

| Module | Function |
|---|---|
| `TOP` | Top-level system integration |
| `GAME_ENGINE` | Gameplay control, movement and collision logic |
| `scoring_system` | Score tracking and game-over management |
| `VGA_CONTROLLER` | Video synchronization and timing generation |
| `VGA_Graphics` | Graphics generation |
| `VGA_Renderer` | Game object rendering |
| `audio_pll` | Audio clock generation |
| `i2s_tone_generator` | Audio tone generation and I2S transmission |
| `wm8731` | Audio codec interfacing |

## System Architecture

```text
                  DE1-SoC FPGA
                        |
                    TOP MODULE
                        |
           +------------+------------+
           |            |            |
       GAME ENGINE   VGA SYSTEM   AUDIO SYSTEM
           |            |            |
      +----+----+    VGA Output   I2S Interface
      |         |                       |
     Ball     Paddle                 WM8731
   Movement   Control                   |
      |                              Audio Out
      |
   Collision
   Detection
      |
   Scoring System
      |
   Game State
```

## Repository Structure

```text
new_pong/
│
├── constraints/     # FPGA pin assignments and constraints
├── ip/              # Quartus IP components
├── pll/             # PLL implementation files
├── pll_sim/         # PLL simulation files
├── ponger/          # Project-related design files
├── src/             # HDL source files
│
├── pong_game.qpf    # Quartus project file
├── pong_top.qsf     # Quartus settings and assignments
└── .gitignore       # Git version-control exclusions
```

## Development & Implementation

The project involves:

1. VGA timing generation and synchronization.
2. Graphics generation and object rendering.
3. Ball and paddle movement logic.
4. Collision detection and boundary handling.
5. Scoring and game-state management.
6. Audio generation and WM8731 interfacing.
7. Integration of individual RTL modules.
8. FPGA synthesis, simulation and hardware implementation.

## Future Scope

- Wireless paddle control using ESP32.
- Enhanced multiplayer functionality.
- Additional audio and graphical effects.
- Further optimization of FPGA resource utilization and timing performance.

---

**Technologies:** VHDL · FPGA · RTL Design · Intel Quartus · ModelSim · VGA · I2S · WM8731 · Cyclone V
