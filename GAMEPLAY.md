# Arena Slash

A one-hit pixel-art survival game. Play a samurai or an onmyōji against semi-futuristic ninja soldiers across a rooftop district and an enclosed combat arena.

## Play

Import `project.godot` in Godot 4.7.x and press F5. The build was checked with Godot 4.7.1.

- **Samurai** moves faster and has the three-hit slash combo and heavy strike.
- **Onmyōji** blasts the marked spot immediately at a fixed distance in the direction of the cursor. Hold right click while descending to slow the fall. Press **E** to blink horizontally, up to 160 px on a 2-second cooldown. The blink takes a held movement direction first, then the side of the cursor, and stops at walls and closed gates.
- **Stage** scrolls right through three rooftop encounters. Endless Overwatch waves use both connected rooftops under one enemy count. Walk through each opened gate to advance.
- **Arena** starts its endless wave sequence immediately and uses the same combat scripts and encounter runner. Open `scenes/Main.tscn` and run the current scene to use it directly.
- **Tutorial** is a separate practice room for the hero selected on the title screen. You can skip a lesson or return to the title whenever you want.

| Input | Action |
| --- | --- |
| A / D or arrows | Move |
| W / Space / Up | Jump |
| Shift | Sprint |
| Mouse | Aim |
| Left click | Samurai light combo or onmyōji spell |
| Right click | Samurai heavy strike or hold to levitate while descending as onmyōji |
| E | Onmyōji blink |
| Esc or Pause | Resume, restart, return to the title, quit, or adjust sound effects |
| F2 or Balance | Pause and open tuning in development builds |
| R / Enter | Retry on the result screen |

A frontal light shatters an enemy shield. A heavy strike, rear strike, or spell defeats the shielded enemy in one hit. Slashes and spell blasts can clear projectiles. Kill bombers while their fuse is lit or sprint out of the blast.

Use cover to break enemy sight. A spotter can report your last position to nearby enemies through cover. Searchers go to that spot and sweep the area before returning to their post or patrol. High-alert enemies roam continuously between attacks. Once the final enemy remains on its own for a short time, the HUD points you toward it.

The Stage has a shield pickup after the first fight. By default it absorbs one hit and grants **0.15 seconds of grace**. Incoming hits during grace spend zero charges. Shield status appears around the samurai and in the HUD. If enabled in Arena, a pickup is available left of the starting position.

## Playing time and personal bests

The stopwatch counts active fights and Stage traversal. Pausing, between-wave rest, scene changes, and the results screen leave it frozen. Stage also records the opening split when the third encounter clears.

Results show your wave, kills, playing time, and coins earned. Retry from there, return to the title, or go straight to Shop & wardrobe. **Records** on the title shows local bests by hero and mode. A run with edited developer balance settings is marked as practice. Tutorial sessions use a separate room and leave your wallet and records alone.

## Balance panel

Use **F2** during either mode when running through the editor or a Windows Balance Tools export. Change the values and select **Save & resume**. Each mode stores its own developer overrides. **Restore defaults** restores the current mode. Public builds load the bundled [Stage](data/balance/stage.tres) and [Arena](data/balance/arena.tres) presets.

| Setting | When it takes effect |
| --- | --- |
| Enemy speed by type | Living enemies use the new speed when play resumes. |
| Starting count and growth by type | The next endless wave uses the new recipe. Stage starts its endless recipe on wave 4. Set a starting count to zero to disable that archetype in endless waves. |
| Enemy shield chance | Applies to eligible endless melee spawns. |
| Groups per opening room | Stage only. Repeats the next opening room's authored roster. |
| Spawn interval, wave rest and living cap | Applies during the run. A cap of zero enables unlimited living enemies. A spawn interval of zero permits immediate spawn bursts. |
| High-alert endless spawns | Sets the share of new endless spawns that roam continuously. The default is 25%. |
| Show sight and search markers | Shows awareness debugging in the developer build. |
| Attack speed and anticipation threshold | Applies on the next attack. Light body animation uses two source anticipation poses below the threshold and one at or above it. The light hitbox still opens immediately. |
| Hero movement, spell, levitation and blink | Adjust speeds per hero, fixed spell range, radius and cooldown, fall speed and time limit while levitating, and blink distance and cooldown. |
| Kill rewards | Set the coin amount per melee, shielded melee, marksman and bomber defeat. Applies as enemies are defeated. |
| Shield availability, durability and grace | Toggles uncollected pickups. Durability is the charge count granted on collection. Grace is measured from an absorbed hit. |

For a dense run, raise the starting counts and living cap and lower time between spawns and waves. Start with one change at a time to see how a setting affects the run.

## Coins and wardrobe

Enemy kills earn coins. The wallet, unlocks, equipped cosmetics, and hero selection live in the local profile. Open **Shop & wardrobe** from the menu to spend coins, equip an owned item, or switch to the original appearance. Import a transparent **512 × 512 PNG** on the matching hero tab to create one local wearable look per hero. The [frame map](assets/sprites/FRAME_MAP.md) shows which cells to draw. Edit packaged listings and coin prices in the Inspector using [cosmetic_catalog.tres](assets/cosmetic_catalog.tres).

Coin purchases and cosmetics work offline. The future payment listings are disabled and use product identifiers reserved for a later storefront integration.

## Animation assets

The fixed-cell PNGs are in [assets/sprites](assets/sprites). The [frame map](assets/sprites/FRAME_MAP.md) records atlas sizes, anchors, clip ranges, and the playback convention. The samurai, melee ninja, marksman and bomber have their own sheets. Slash, projectile, shield and blast effects use separate sheets. The visual rig plays them from combat state and keeps the player's slash aligned with the cursor.

For level editing, open [Stage.tscn](scenes/Stage.tscn) and use the [stage kit guide](RUNBOOK.md#customize-stage-in-godot) for prop dimensions, reusable scenes, cover settings, and spawn routes.

The tuning fields are in [run_tuning.gd](scripts/run_tuning.gd). Stage layout and markers are in [Stage.tscn](scenes/Stage.tscn), and the shared encounter runner is in [wave_manager.gd](scripts/wave_manager.gd). See the [runbook](RUNBOOK.md) for enemy behavior, patrol routes, expansion, and shipping.
