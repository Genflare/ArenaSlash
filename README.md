# Arena Slash

A one-hit pixel-art action game built in Godot. Play as a samurai or an onmyōji, fight through rooftop encounters or endless arena waves, and earn coins for local cosmetic unlocks.

This repository contains the editable source for version 0.2.0.

## Run locally

1. Install Godot 4.7.1.
2. Clone or download the repository.
3. Import [project.godot](project.godot) in Godot Project Manager.
4. Open the project and press F5.

The title screen leads to Stage, Arena, Tutorial, Records, and Shop & wardrobe. Windows executables and export archives remain outside source history.

## Controls

| Input | Action |
| --- | --- |
| A / D or Left / Right | Move |
| W / Space / Up | Jump |
| Shift | Sprint |
| Mouse | Aim |
| Left click | Samurai light combo or onmyōji spell |
| Right click | Samurai heavy strike; hold while descending to levitate as onmyōji |
| E | Onmyōji blink |
| Esc / Pause | Pause menu and sound settings |
| R / Enter | Retry from the result screen |
| F2 | Development balance panel, when enabled |

Use cover to break sight, clear projectiles with attacks, and escape bomber blasts. The [gameplay guide](GAMEPLAY.md) explains awareness, shields, timing, records, coins, and cosmetics.

## Modes and persistence

- **Stage:** connected rooftop encounters followed by endless waves.
- **Arena:** endless waves in an enclosed combat space.
- **Tutorial:** a separate practice room for the selected hero.

Wallet, unlocks, equipped looks, hero selection, and personal records are stored locally. Tutorial sessions leave the campaign wallet and records alone. Payment listings are reserved for a future integration and remain disabled.

## Repository guide

| Path | Contents |
| --- | --- |
| [scenes](scenes/) | Menus, modes, heroes, enemies, and reusable stage parts |
| [scripts](scripts/) | Combat, awareness, progression, profiles, and UI |
| [data](data/) | Balance presets, lessons, and awareness profiles |
| [assets/sprites](assets/sprites/) | Character atlases and visual effects |
| [FRAME_MAP.md](assets/sprites/FRAME_MAP.md) | Sprite dimensions, anchors, and animation ranges |
| [RUNBOOK.md](RUNBOOK.md) | Level editing, tuning, expansion, and shipping |
| [VALIDATION.md](VALIDATION.md) | Checks performed for this publication |

Stage and Arena share combat scripts and the encounter runner. Edit their bundled balance presets under data/balance. For layout, start with scenes/Stage.tscn and the runbook's stage-kit guide.

## Check the project

After first import, these commands check editor loading and a short headless startup. Replace godot with your engine executable:

    godot --headless --path . --editor --import --quit
    godot --headless --path . --quit-after 120

These checks do not replace a visual playthrough. See VALIDATION.md for the checks actually run.

## Licensing

No project-wide license file was supplied in the source archive. Godot retains its own license. A public source repository does not itself specify reuse terms for the game's code or artwork.
