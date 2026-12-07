# Arena Slash sprite sheets

The game has original fixed-cell pixel animations for the samurai, onmyōji, three types of cyber ninja, and their effects. The transparent PNGs use nearest-neighbor sampling. Frame indexes start at zero and read across each row. Draw facing right. Keep the same cell grid and anchor when replacing a sheet.

| Sheet | Cell and columns | Anchor | Clip ranges |
| --- | --- | --- | --- |
| `samurai.png`, `samurai_crimson.png` | 64 × 64, 8 columns, 8 rows | Feet at (32, 56) | `idle` 0–5, `run` 6–13, `jump` 14–16, `fall` 17–19, `light_0` 20–27, `light_1` 28–35, `light_2` 36–43, `heavy_windup` 44–47, `heavy` 48–54, `death` 55–61. Cells 62–63 are unused. |
| `onmyoji.png`, `onmyoji_moon.png` | 64 × 64, 8 columns, 8 rows | Feet at (32, 56) | `idle` 0–5, `run` 6–13, `jump` 14–16, `fall` 17–19, `cast` / `light_0` 20–27, `levitate` 28–35, `death` 36–42. Cells 43–63 are unused. |
| `melee.png`, `ranged.png`, `bomber.png` | 64 × 64, 8 columns | Feet at (32, 56) | `idle` 0–5, `walk` 6–13, `attack_windup` 14–18, `attack` 19–24, `death` 25–31. `bomber.png` also has `fuse` 32–37. |
| `blast.png` | 160 × 96, 4 columns | Blast origin (80, 60) | `explode` 0–7 |
| `slash.png` | 160 × 96, 4 columns | Aim origin (20, 48) | `light_0` 0–6, `light_1` 7–13, `light_2` 14–20, `heavy` 21–27 |
| `shield.png` | 64 × 64, 6 columns | Effect center (32, 32) | `shield_pickup` 0–5, `shield_absorb` 6–11, `shield_break` 12–17 |
| `projectile.png` | 32 × 24, 4 columns | Projectile center (16, 12) | `idle` 0–3, `deflect` 4–8 |

The first two samurai light-attack cells are anticipation poses. The rig shows one or two of them according to attack speed. The third cell is the body’s impact pose. Gameplay starts the separate aim-directed slash effect during the active window. Each slash, heavy strike, projectile release, and explosion has a distinct first impact frame. Death and explosion hold their terminal frame until the actor cleanup. Shield and slash effects hide when playback ends.

The onmyōji cast gesture starts with the hand near the chest, then moves the talisman forward. The aim marker shows the fixed spell range and the world blast resolves on cast input. `levitate` loops while slow fall is active. The onmyōji casts play every body pose in order.

For a wardrobe sheet, start from that hero’s PNG. Draw into its existing frames and save a transparent 512 × 512 PNG. Previews use the first cell at (0, 0). Keep the matching hero’s frame order and foot anchor. `PixelRig.set_sheet_override()` accepts the texture after the role is selected, keeps the current frame and offsets, and returns `false` for a non-hero role or wrong atlas size. Pass `null` to return to the original outfit.

The source generator is `draw-sheets.mjs`. Run it with Node.js from this folder to regenerate the sheets. If a clip needs extra cells, update both the generator and the frame table in `scripts/pixel_rig.gd`.
