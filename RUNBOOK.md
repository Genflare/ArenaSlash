# Arena Slash project runbook

**7 December 2026 · Current build and expansion guide**

Arena Slash is an original pixel-art game about a samurai fighting semi-futuristic ninja soldiers. The scrolling Stage opens with three teaching encounters, then runs endless escalating waves until the player dies. The standalone Arena is playable from the mode menu and directly from its scene. Both use the same actors, combat and encounter runner. Import [project.godot](project.godot) in Godot 4.7.x and use F5. The desktop project was verified with Godot 4.7.1.

## Experience and controls

- The Stage follows the player to the right. Teach basic melee, then shield and ranged pressure, then a bomber plus ranged or melee pressure. After that, keep spawning escalating waves in the final combat ground. The early encounters use gates that open once the spawn queue and living enemies are cleared. Keep the floor continuous and ranged ledges reachable from ground level. Show wave, enemy count, time and shield charges. Restart the current mode from its entrance with R or Enter after death.
- Use A/D or arrows, W/Space/Up to jump, Shift to sprint, cursor to aim, left click for the three-hit light sequence, and right click for heavy. Preserve live cursor aim and movement through attacks. Slash projectile deflection and the bomber interrupt are available in both modes.
- In an editor run or internal balance export, press F2 or use the Balance button. It pauses active gameplay. Settings apply to the current mode and persist locally across restarts. Restore defaults from the panel.

## Player loop, tutorial, and records

- **Pause and exit.** Esc or the player-facing Pause button opens a menu with Resume, Restart, Main menu, and Quit game. Ask for confirmation before ending the active session. Retain coins already earned. Tutorial uses the same menu, and the developer Balance panel remains a separate tool. Closing either panel resumes the same scene and physics state.
- **Optional tutorial.** Choose the hero and open Tutorial from the title menu. Practice in a separate room with the real player controller. Define each hero’s lessons as ordered Inspector-editable resources with instructions, completion checks, and target placement. Include ordinary movement and character-specific attacks or abilities. Provide Skip lesson and Back to menu. Practice grants neither run records nor coins. Add future heroes by filling in a lesson set and reusing the existing checks when possible.
- **Playing-time timer.** Display a physics-based stopwatch during Stage and Arena. Count controllable Stage travel and active encounters, including attack and spawn timing during a fight. Exclude pauses, between-wave rest, results screens, and scene loads. Stage records a speed split when the last opening encounter clears, before the first endless-wave rest. Display it on results and Records. Arena and Stage record highest wave reached and longest active survival per hero and mode after defeat. Use the shipped tuning to qualify for records. Developer overrides mark that run as practice.
- **Results.** Show wave, kills, playing time, and coins earned. Highlight personal bests and show the Stage opening split if it was completed. Offer Retry, Main menu, and Shop & wardrobe. Records are local and stay available after restarting the app.
- **Combat audio.** Keep an offline cue bank for samurai swings and heavy strikes, onmyōji cast/blink, enemy telegraphs, projectile clearing, bomber fuse and blast, shield changes, damage, and defeat. Fire sounds on the same gameplay events that drive visual effects. Spatialize combat cues and cap repeated voices during dense waves. Expose sound-effect volume in Pause.

| Owner | Integration contract |
| --- | --- |
| Flow | Own Pause, title navigation, Stage/Arena timer and results, and wave transitions. Pause exposes `configure(restart, leave)` and `open()`. The wave runner exposes `is_playing()` and `opening_cleared`. |
| Tutorial | Own the standalone tutorial scene, lesson resources, and practice targets. Reuse the common pause menu and selected hero. Verify each path and lesson skipping. |
| Records | Own offline personal bests and the Records screen. Expose `record_opening(hero, time)`, `record_run(scrolling, hero, wave, time)`, and `format_time(time)` via `RunRecords`. Keep speed and endurance bests independent. |
| Audio | Own the cue bank and actor audio hooks. Expose `CombatAudio.play(cue, position)` with local volume control. Verify distinct cues, voices, and mute in Godot. |

Verify pause and resume through the regular entry points, tutorial for both heroes, timer behavior through paused, traversal, rest and result states, profile records after relaunch, result navigation, and combat cues. Release testing remains a later milestone.

To edit practice, open [Tutorial.tscn](scenes/Tutorial.tscn) and select **Lesson Sets**. [Samurai](data/tutorial/samurai.tres) and [Onmyōji](data/tutorial/onmyoji.tres) are separate ordered resources. Edit each lesson's **Title**, **Instructions**, **Check**, **Amount**, and **Target Offset**. Target offsets are relative to `PlayerSpawn`. Amount is measured in pixels for movement, jump, and blink, and seconds for sprint and levitation. Add a lesson set using a new hero's stable ID. Add a check in the [tutorial lesson type](scripts/tutorial_lesson.gd) only when the existing checks cannot express it.

Personal bests use `user://arena_slash_records.cfg`. Combat audio uses the packaged WAVs in [assets/audio/combat](assets/audio/combat). The [cue bank](scripts/combat_audio.gd) loads stable cue names from the folder. Keep actor cue calls on committed gameplay events such as a blast, a blocked spell, or a shield break. Run the [Python cue generator](assets/audio/combat/generate.py) to regenerate the original WAVs.

Godot 4.7.1 checks exercised pause/quit confirmation, the separate tutorial for both heroes, timer freezes during pauses, wave rest and results, saving and relaunching with records and SFX volume, and the shop link from results. Combat smoke checks covered the full cue bank, actual actor triggers, voice limits, and mute. The Stage and Arena encounter regression checks also passed after moving wave transitions onto physics time.

## Combat and balance contract

- One hit kills an unprotected actor. The stage offers an optional shield after encounter 1. Mode tuning exposes pickup availability, whole-number durability with a default of one, and a 0.15 s grace window. Every absorbed hit starts that window. Incoming hits during grace consume zero charges. A single melee swing, projectile, or bomber blast resolves once. A frontal light breaks an enemy shield. A heavy or rear hit defeats the shielded enemy.
- One live `RunTuning` resource per mode is supplied by the `Balance` autoload. Spent charges and attack or wave progress belong to the current run. The panel and gameplay share the same resource, so controls use the values shown. Enemy speed changes affect living enemies. Wave roster, count and scaling settings apply for wave recipes generated after the change. Cadence, rest and living cap apply during the run.
- The in-game panel exposes walk speeds by enemy type, starting count and growth by type, shielded-enemy chance, spawn interval, wave rest, living cap, player attack speed, one- and two-frame anticipation threshold, shield availability, durability and grace. Groups per opening room repeat the authored Stage rosters, paced by the shared interval and living cap. The wave runner owns the live enemies for its run and stops advancing when the player dies.
- [game.gd](scripts/game.gd) assigns the mode’s `RunTuning` before adding the player to the tree. [wave_manager.gd](scripts/wave_manager.gd) does the same for enemies and pickups. The game uses `configure(tuning, scrolling)`, `start()`, `stop()`, and the `wave_started(wave)`, `count_changed(alive)`, and `status_changed(title, instruction)` signals. The player exposes `shield_charges`, `shield_changed(charges)`, `collect_shield()`, and `receive_hit()`. A shield pickup consumes itself when `collect_shield()` succeeds. Send hostile impacts through `receive_hit()` so shield and grace apply consistently.

## Animation contract and pixel art

Use original fixed-cell transparent PNG sheets, nearest filtering, and a right-facing base. Actor cells are 64 × 64 px with feet at (32, 56). At runtime the feet align to the player body at y = 28 and enemy body at y = 24. The slash effect uses a separate larger fixed-cell sheet anchored at its source and rotates with AimPivot along +X. Character sprites mirror at the visual root. World collision, hitboxes and muzzle remain on gameplay nodes. Use a dark city palette, a readable light-clothed samurai and distinguishable neon accents on close-range, ranged and bomber ninja soldiers.

The Player, Enemy, and Projectile scenes have a `$Visual` sprite. The player also has `$AimPivot/SlashFx`. The [pixel rig](scripts/pixel_rig.gd) exposes `set_role(role)`, `set_facing(direction)`, and `play_clip(clip, duration = 0.0, restart = false, anticipation = 0)`. Roles use `player`, `melee`, `ranged`, `bomber`, `projectile`, `slash`, and `shield`. Combat calls hooks at gameplay transitions and supplies the actual tuned phase durations. See the [frame map](assets/sprites/FRAME_MAP.md) for cell grids, origins, clip ranges, and how to regenerate the art.

| Visual | Clips and timing |
| --- | --- |
| Samurai movement | `idle`, `run`, `jump`, `fall`. Loop idle/run; hold or loop airborne poses until the next state. |
| Samurai light | `light_0`, `light_1`, `light_2`. The slash effect and hit window start together. The body shows two short source anticipation poses below the speed threshold and one at or above it. The third swing has a distinct silhouette and recovery. |
| Samurai heavy | `heavy_windup` covers 0.20 s at base speed. Then `heavy` covers 0.18 s active and 0.34 s recovery at base speed. Contact begins with `heavy`. |
| Samurai shield and defeat | `shield_pickup`, `shield_absorb`, and `shield_break` layer over motion. `death` is terminal. |
| Ninjas | `idle`, `walk`, `attack_windup`, `attack`, `shield_break`, `death`. Melee windup is 0.45 s and ranged windup is 0.40 s at base. The first attack frame marks contact or projectile release. |
| Bomber | `fuse` runs for 0.50 s. Defeat during the fuse selects `death`. A completed fuse selects terminal `explode`, with the blast at its first frame. |
| Effects | Aim-directed `light_0` through `light_2` and `heavy`, projectile `idle` and `deflect`, and shield pickup, impact and break. Optional clips use a fallback sprite/pose and gameplay stays clocked by the combat scripts. |

## Customize Stage in Godot

Open [Stage.tscn](scenes/Stage.tscn) in Godot's 2D editor. Drag a node with the Move tool or edit its Inspector **Transform → Position**. Duplicate only the part you want to reuse, then move the duplicate. Move and resize the collision pieces through their Inspector fields so the visible art and physical shape stay aligned.

| To change | Where and how |
| --- | --- |
| A shrine, relay, vent, pole, or arrow | Expand `StageProps`. These are named `Sprite2D` nodes. Replace **Texture** or drag a kit PNG into that group. The existing sprites use their top-left corner as the origin, with **Centered** off and nearest filtering. These props provide scenery only. |
| Sign text or position | Select a sign under `StageProps/Signs` and change **Title**, **Badge**, **Span**, or **Accent**. Duplicate an existing sign or add a [Roof Sign](scenes/stage_kit/RoofSign.tscn). Increase Span for longer text. |
| A walkway, ledge, or footbridge | Select a node under `Platforms` or add a [Rooftop Platform](scenes/stage_kit/RooftopPlatform.tscn). Set **Span** in pixels, **Accent**, and optional **Artwork**. Its origin is at the top center of the walkable surface. The footbridge's decorative underside is the `BridgeSupportArt` child and moves with the deck. Resize that child separately if you change the deck span. |
| Cover and sight lines | Select a node under `SightScreens` or add a [Sight Screen](scenes/stage_kit/SightScreen.tscn). Edit **Span**, **Height**, **Accent**, and optional **Artwork**. Default cover blocks sight on layer 8 and lets actors pass behind it. Enable **Blocks Movement** for solid cover on layers 1 and 8. Leave a traversable route for ground enemies. The origin is bottom center. |
| An encounter gate | Move the existing `EntryGate` or `ExitGate` under its encounter or add an [Encounter Gate](scenes/stage_kit/EncounterGate.tscn). Edit **Starts Closed** and optional **Open Artwork** and **Closed Artwork**. Use the required node name so the wave runner can open and close it. Keep `Enter` just past the entry gate and the closed exit ahead of the fight. |
| Where the hero or pickup starts | Move the root `PlayerSpawn` or `ShieldPickupSpawn` marker. Keep the hero on the entrance side of the first trigger and the pickup on a surface reachable with one jump. |
| Enemy spawns and patrols | Move an [Enemy Spawn](scenes/stage_kit/EnemySpawn.tscn) under an encounter's `Ground` or `Air` group. **Patrol Route** selects a route node. Its direct `Marker2D` children are the waypoints, in tree order. Move those waypoints when relocating a ledge or cover. Keep air spawn markers and their routes over the same reachable ledge. Overwatch uses its own `Ground` and `Air` for the opening fight, then `Endless/West` and `Endless/East` for the sustained waves. |
| Sky and skyline | Select `Scenery` for **Stage Width**, **Floor Y**, and the sky colors. The two suns are individual sprites under `Scenery/Suns`. When changing level dimensions, align the root camera bounds, floor collider, end boundary, and scenery dimensions together. |

### Stage art kit and placement sizes

Dimensions below are in pixels. Files under [assets/stage_kit](assets/stage_kit) are transparent PNGs with dimensions in the filename. Existing PNG props are placed at 1:1 scale with a top-left origin.

| PNG or reusable scene | Dimensions | Placement or collision |
| --- | --- | --- |
| `outer_shrine_306x192`, `overwatch_shrine_444x200`, `east_shrine_380x214`, `night_watch_shrine_414x202` | 306 × 192, 444 × 200, 380 × 214, 414 × 202 | Shrine scenery. The width includes the roof overhang. |
| `relay_walk_west_92x356`, `relay_walk_east_92x322`, `bridge_relay_92x396`, `east_relay_92x372`, `night_watch_relay_92x392` | 92 × 356, 92 × 322, 92 × 396, 92 × 372, 92 × 392 | Relay mast scenery. Align the bottom with the roof. |
| `roof_post_20x169` and `roof_vent_68x86` | 20 × 169 and 68 × 86 | Decorative rooftop details. |
| `route_arrow_38x12` | 38 × 12 | Place below the floor edge. Flip horizontally for a left arrow. |
| `bridge_support_270x94` | 270 × 94 | Decorative underside. The platform scene supplies the deck's collision. |
| `outer_sun_214x214` and `overwatch_sun_256x256` | 214 × 214 and 256 × 256 | Backdrop sprites drawn behind the skyline. |
| `RoofSign.tscn` | 163 × 34 by default | Editable lettering, badge, width and accent. Top-left origin. |
| `RooftopPlatform.tscn` | 184 × 38 art by default, with a `Span` × 14 collider | One-way movement surface. Use a `Span` × 38 PNG for 1:1 artwork. |
| `SightScreen.tscn` | 104 × 94 by default | The art and sight rectangle use `Span` × `Height`. The same rectangle blocks movement when enabled. |
| `EncounterGate.tscn` | 52 × 264 art and 26 × 740 closed collider | Bottom-center origin. The closed barrier blocks movement and sight above the painted posts, so jumping over the artwork cannot skip the gate. |
| `EnemySpawn.tscn`, player and pickup markers, and route waypoints | Point markers | Their positions guide gameplay. They have no raster area or collider. |

### Actor and effect atlases

Use the [sprite frame map](assets/sprites/FRAME_MAP.md) for clip ranges, which cells to draw, and replacement rules.

| Sheets | Full image dimensions | Cell and anchor |
| --- | --- | --- |
| Samurai, onmyōji, Crimson Ronin, and Moon Robes | 512 × 512 each | 64 × 64 cells, 8 × 8 grid, feet at (32, 56). |
| Melee ninja and marksman | 512 × 256 each | 64 × 64 cells, 8 × 4 grid, feet at (32, 56). |
| Bomber | 512 × 320 | 64 × 64 cells, 8 × 5 grid, feet at (32, 56). |
| Slash and blast | Slash 640 × 672, blast 640 × 192 | 160 × 96 cells with 4 columns. Slash aim at (20, 48), blast origin at (80, 60). |
| Shield | 384 × 192 | 64 × 64 cells, 6 × 3 grid, effect center at (32, 32). |
| Projectile | 128 × 72 | 32 × 24 cells, 4 × 3 grid, projectile center at (16, 12). |

After edits, run the stage and walk through the moved encounter. Verify the hero can reach each new platform and the shooter who spawns there. Check that a moved screen breaks an enemy's sight at eye height and that a walk-behind screen remains passable. If a gate or spawn moved, clear the encounter and check that the next wave's HUD and both Overwatch spawns still work.

## Expand a stage or encounter

1. Use [Stage.tscn](scenes/Stage.tscn) as the layout reference. A scrolling root uses [game.gd](scripts/game.gd) with `scrolling` enabled, its own `camera_bounds`, `$PlayerSpawn`, and `$WaveManager`. Set the world collision, camera bounds, and backdrop to the new route width. Add individual kit props under `StageProps` and keep gate and spawn ownership under `Encounters`.
2. Place room nodes under `$Encounters` in left-to-right trigger order. Each room needs `Enter` and ground spawn markers under `Ground`. Add `Air` markers above ledges whenever the room includes ranged units. Place an initially open `EntryGate` to the left of `Enter`, and an initially closed `ExitGate` to the right of each room the player must clear to advance. Use [stage_gate.gd](scripts/stage_gate.gd) and give both player and enemy enough space inside the gates. The final room becomes the endless combat space.
3. Add a matching entry to `OPENING_ROSTERS`, `ROOM_NAMES`, and `ROOM_HINTS` in [wave_manager.gd](scripts/wave_manager.gd) for every room. They are indexed by room order. Update all three when inserting or moving a room. With the existing three rooms, the endless recipe begins at wave 4. `$ShieldPickupSpawn` is the optional single pickup marker for each current mode.
4. For a separate selectable stage, add its scene path and launch option in [mode_menu.gd](scripts/mode_menu.gd). Every scene with `scrolling = true` currently shares the Stage balance preset. Give scenes distinct preset keys in [balance.gd](scripts/balance.gd) if players need independent settings per stage.

## Expand combat, art, or tuning

| Change | Where to start |
| --- | --- |
| Rebalance an existing run | Use F2. Each enabled enemy type starts at its configured count, plus the whole-number part of growth × elapsed endless waves. A zero starting count disables that type in endless waves, and an empty recipe waits for usable counts. Opening groups repeat each room’s authored roster. Arena defaults to a ranged cap based on its air markers and a bomber cap of four. Higher starting counts can raise those caps. |
| Add a balance control | Export a field with bounds in [RunTuning](scripts/run_tuning.gd), set the mode defaults in [Stage](data/balance/stage.tres) and [Arena](data/balance/arena.tres), give it a label and group in [balance_panel.gd](scripts/balance_panel.gd), and read it from the live resource in the owning script. For developer builds, [balance.gd](scripts/balance.gd) persists exported fields in `user://arena_slash_balance.cfg`. Use Restore defaults to test changed defaults on a machine with saved settings. |
| Add an enemy look | Reuse the matching behavior and its existing clips where possible. Keep the sheet grid and feet anchor or update the sprite rig’s sheet definition and the frame map together. Add a distinct silhouette and readable windup for each threat. |
| Add a new behavior or attack | Wire the actor state and timing in [enemy.gd](scripts/enemy.gd) or [player.gd](scripts/player.gd), then hook the authored clips to the state transitions. For a new enemy category, update `Kind`, the visual role, and the [runner’s unit mapping and recipe](scripts/wave_manager.gd). Test it first in isolation, then in a mixed wave. Keep gameplay hit identity and terminal states in the actor scripts. |
| Change the source or distribute a build | Keep scenes, scripts, UID files, PNGs, import settings, and the sprite generator together in source control. Godot regenerates the `.godot/` cache. A standalone release needs a target platform, Godot export templates, an export preset, and a launch test on the target. |

When delegating an expansion, write the affected paths and acceptance checks here first. Assign stage layout and spawning, combat behavior and tuning, and sprite sheets and frame maps as separate tasks. Give integration one owner across both game modes.

## Verification after an expansion

The desktop check on Godot 4.7.1 used the normal movement, jump, and attack inputs to collect the Stage shield and clear all three opening rooms into wave 4. A separate Arena check confirmed its opening wave starts and the samurai can jump onto all three ranged ledges from the floor. Encounter smoke checks covered repeated endless waves and stopping on death, and integration checks covered retry and saving balance settings.

- Run Godot import and exercise Stage plus Arena through their normal entry points. Traverse all three Stage encounters and confirm repeated post-intro waves. Verify settings persistence, run reset and death stopping spawn progression. Check the balance panel at the project viewport size.
- Check shield availability, durability at one and above one, simultaneous damage with and without grace, expiry, melee swing identity, projectile deflection and bomber interruption. Check final clip priority, visual anticipation at both settings, left and right facing, and an airborne directional attack.
- For layout changes, use normal movement and attacks through each gate once. Try the pickup, check that the lowest route reaches every required ranged enemy, and confirm the finale spawns again after a clear. Check both the restored defaults and a dense preset that exercises the living cap and wave timing.
- Record the Godot version, mode, relevant preset, and highest wave reached. The current playable target is the desktop Godot project. Standalone packaging and sustained performance at uncapped enemy counts need their own verification.

## Weapons, enemies, and the onmyōji

Select a hero before entering either mode. The samurai uses the existing three slashes and heavy attack, and moves and sprints faster. The onmyōji casts with left click. The blast resolves in the same physics tick at the fixed distance shown by the aim marker. It deals one lethal hit per enemy in range and can clear shots. Its default range is 285 px and radius is 58 px. Hold right click while descending to slow the fall for a limited time per jump. Press E to blink horizontally, up to 160 px, with a 2.0 s cooldown. A held movement direction takes priority over cursor direction. The blink sweeps the player collider and stops at terrain or a closed gate. It is available on the ground or in the air. A blocked blink that makes no usable movement spends no cooldown. Damage protection continues to come from the existing shield and grace rules. Expose blink distance and cooldown in developer Balance. Show blink readiness and cooldown in the onmyōji HUD.

- **Weapon expansion.** Give each weapon a stable ID and an equipment slot on the hero. Reuse the input, movement, hurtbox, one-HP damage, and shield pipeline. Put attack geometry, timing, combo or cooldown, projectile or area behavior, and animation cue names together for each weapon. When introducing swappable weapons, extract the samurai slash and onmyōji spell into two definitions before adding a third configuration. Share a behavior implementation for attacks that only differ in speed, reach, count, or visuals. Add a behavior for a genuinely different delivery such as a traveling arrow. Pick a weapon before the run and snapshot its tuning per attack. Give each target one result per attack and apply the existing rules for defensive interactions. Plan the motion and effect hooks before drawing. Check typical, minimum, and maximum tuning in both modes.
- **Enemy expansion.** Start with one readable telegraph, one time of impact, a movement profile, and a death reason. Reuse the current enemy behavior for visual variants. A new behavior needs a stable archetype, a representation in the roster and its spawn markers, visual roles and cues, a per-kill reward, and a balance control where it affects wave pressure. Keep damage and enemy defeat centralized. Verify it solo and then in a mixed wave, including cast/attack interruption, a player defeat, cleanup, and a low living cap. Before adding several categories, replace the parallel mode roster counters with role-keyed entries so adding a category doesn’t require extending several arrays in lockstep.

## Cosmetics, rewards, and shop

- **Cosmetics.** Start from the matching hero’s sheet and follow the [frame map](assets/sprites/FRAME_MAP.md). Both heroes use right-facing transparent 64 × 64 cells, eight columns, eight rows, and a foot anchor at (32, 56). The render rig accepts a compatible sheet override. Hitboxes, effects, damage, and speed stay in the actor. To add a packaged skin, put the PNG in `assets/sprites`, add it to the Inspector’s [cosmetic catalog](assets/cosmetic_catalog.tres), and set a stable ID, hero, and coin price. To use a personal skin, choose the matching hero under Shop & wardrobe and import the PNG. Each hero has one local slot.
- **Coins.** Credit a player-caused defeat once, including spell kills. Use Balance to set the reward separately for melee, shielded melee, ranged, and bomber units. A bomber’s self-detonation, enemy cleanup, or retry grants no coins. The profile stores the wallet, owned and equipped cosmetics, and selected hero across runs. The run HUD shows the wallet and the result shows coins earned that run.
- **Shop.** Coin offers have a stable item ID, hero ID, compatible sheet, and adjustable coin price. Purchasing grants ownership once. The player can switch to the owned skin or its original look. Future real-money offers carry a product identifier and stay visibly unavailable in this build. A later platform integration will load localized prices, verify purchases outside the local save, and reconcile entitlements and refunds before enabling those offers. Coin spending and cosmetic unlocks work with the current local profile.

### Implementation and checks

| Owner | Task |
| --- | --- |
| Hero gameplay | Implement hero profiles at spawn, distance-locked spell circles, jump/levitation and faster samurai movement using the existing player, combat and hurtbox contracts. Verify fixed range, slow fall, grace, and normal controls. |
| Sprite and cosmetics | Create the onmyōji and cosmetic sprite sheets, implement fixed-cell sheet override and art hooks, and document the new clip order. |
| Profile and shop | Implement the persistent wallet, adjustable catalog, wardrobe import and equip flow, and player-defeat coin signal for both game modes. Test buy, equip, restore defaults, and locked future offers. |
| Integration | Wire hero selection, shop entry, balance controls and HUD. Verify both modes, both heroes, and profile persistence on a clean save. |

## Enemy awareness and extended Stage

Use one awareness controller per enemy and keep each archetype's attack logic in [enemy.gd](scripts/enemy.gd). An awareness state decides where to move and whether an attack may start. A separate attack state owns windup, release, recovery, fuse and defeat. Give an actively sighted target priority over a search or patrol. The wave runner owns encounter membership and keeps clearing conditions tied to living enemies and queued spawns.

### Sight, losing sight, and searching

| Situation | Rule |
| --- | --- |
| Acquire | About every 0.10 s, test the distance and angle from the enemy's eye to the player, then ray-test room geometry marked as sight cover. A clear ray inside the forward cone gives direct sight. Give an enemy in active pursuit a wider cone. Stagger checks across enemies. |
| Visible | Update the last seen position only on a successful sight check and use the archetype's attack rules. Direct sight takes precedence over reports. |
| Lost | On a blocked sight check, keep the last successful position and stop starting new attacks. Head toward that stored point during the 0.20 s grace period for brief occlusion. Enter investigation if sight stays broken. A clear ray at any point resumes pursuit. |
| Investigate | Run to within 24 px of the last seen position or the most useful reachable point on the current lane. If the target is above reach or the enemy gains less than 8 px toward its current waypoint in 0.8 s, start the search from the nearest reachable point. Use a 3 s travel timeout so a stale report cannot send an enemy across the entire roof. |
| Search | Face both ways at the investigation point and sweep a short part of the patrol lane. Start at about 2.5–4 s and 90–150 px by archetype. When time expires, a guard returns to its post and a patrol resumes its route. Sight interrupts the search immediately. |

### Attack behavior by enemy

| Enemy | With direct sight | On lost sight |
| --- | --- | --- |
| Melee | Chase along the current ground route. Start the existing telegraphed slash in reach and lock facing during commitment. | A committed swing can finish. Pursue the last seen location after the swing and sight-loss grace. |
| Shielded melee | Use the melee rules with the frontal shield. Begin the swing at a slightly shorter range and keep a readable windup. | Use the melee rules while keeping the shield behavior active. |
| Ranged marksman | Keep distance along its ledge or ground lane. Start the existing windup with sight and release only if the line is clear at the firing frame. | Cancel a shot whose firing line is blocked. Investigate and search on the accessible part of the lane. |
| Bomber | Sprint toward the sighted player and light the fuse at close range. | Before committing, chase the last seen location and run a short search. A lit fuse finishes even if the player leaves sight. |

### Nearby alerts and patrol profiles

Only an enemy with direct line of sight emits a report. Send its last confirmed player position and timestamp to living allies within its alert radius in the same active encounter. Reports travel through cover. A recipient with a newer observation or direct sight keeps its own target. Other recipients investigate the reported point and then search. Receiving a report never triggers sending one. If a recipient later gets direct sight by itself, it can send its own report. Send the first report immediately, then give each sender a 1.5 s cooldown that also applies when it briefly loses and regains sight. A repeat during uninterrupted sight requires the player to have moved at least 96 px since the last report.

| Starting values to playtest | Melee | Shielded melee | Marksman | Bomber |
| --- | ---: | ---: | ---: | ---: |
| Sight range | 360 px | 320 px | 600 px | 420 px |
| Forward cone | 120° | 110° | 110° | 135° |
| Nearby alert radius | 250 px | 280 px | 430 px | 180 px |
| Search duration | 3 s | 3 s | 4 s | 2.5 s |
| Search radius | 110 px | 90 px | 150 px | 120 px |

- **Guard.** Hold a post after returning and scan on a slow turn. Use this for early teaching encounters.
- **Patrol.** Follow authored lane waypoints with an occasional short pause. Return to the patrol after a search expires.
- **High alert.** Keep roaming continuously between patrol waypoints, with shorter sight-check intervals, faster patrol speed, and wider forward vision. Draw these as a distinct roster variant of an existing enemy. Start with 25% of endless spawns. High alert increases the chance of spotting the player through movement and scanning while still requiring a clear sight ray.
- **Developer levers.** Edit the [archetype resources](data/awareness) for sight distance, cone, check interval, lost-sight grace, investigate timeout, search time and radius, alert radius, and repeat interval. The roster assigns patrol mode and the scene marker supplies its lane. Developer Balance exposes the endless high-alert percentage and the overlay for state, sight ray, last seen marker, and report origin. The public build uses the bundled values.

### Terrain and wave integration

Keep the three opening encounters and extend the stage from 3,824 px to about 5,600 px. Put most of the extra width into the final wave area. Both connected rooftops are active together in each endless wave and share one counter. Give the area two or three intentional sight breaks, a legal ground route between the rooftops, and reachable elevated marksman positions. Mark designated cover and closed gates as sight blockers. Keep thin one-way ledges clear to sight by default. Give each rooftop ground and air spawn markers, visible patrol lanes, and at least two ways to regain sight so a survivor or searcher can always be found. Keep every spawn marker in the active encounter bounds. Avoid spawns on top of the player or beyond a closed gate.

Add scene markers for patrol routes and reachable investigation points. Extend the existing runner to select a valid marker and assign the route and awareness profile before adding an actor to the tree. Use encounter membership for radio recipients and cleanup rather than scanning the whole scene tree. When the end of a wave is down to one living enemy, show its general direction in the HUD after a short delay. Keep the existing rule that all enemies and queued spawns must be cleared before the next wave.

| Integration point | Responsibility |
| --- | --- |
| Enemy scene and script | A child awareness component samples eyes, cover, and the active player. It exposes current state, movement goal, and direct sight. The actor feeds that goal into its current locomotion and uses direct sight when deciding whether it may start an attack. Attack phases, projectiles, shields, coins, and death stay in the existing combat code. |
| Wave runner | Register each living enemy with its encounter, bind its awareness profile and route before spawn, and deliver a direct report to nearby living members only. Carry the report source, observed position, and physics time. Death, retry, and leaving a mode clear pending reports with the run. |
| Stage scene and developer HUD | Use one collision mask for sight cover. Add the tagged blockers, route markers, and ground/elevated spawn markers in the stage scene. Keep the overlay and the awareness tuning controls behind the existing developer feature gate. |

For future behavior changes, verify one cover-and-corner encounter with each existing attack behavior before tuning mixed waves across both rooftops.

### Build and testing handoff

| Assignment | Contract and checks |
| --- | --- |
| Enemy AI | Own awareness component, archetype presets, and the enemy's existing attack integration. Enemy exposes `sighting_reported(position, radius, observed_at)`, `hear_alert(position, observed_at)`, `patrol_mode`, and `patrol_route`. Patrol modes are guard, patrol, and high alert in that order. Test direct acquisition, committed attacks, lost sight, timed search, resuming a route, and reports with no direct sight. |
| Waves | Use only enemies owned by the active encounter to deliver alerts, even through cover. Do not queue or relay them. Feed each actor its mode and route before spawn. Read an adjustable `high_alert_percent` for endless spawns and keep both rooftops in a single Overwatch wave. Emit `last_enemy_hint_changed(hint)` for the HUD. Verify spawn caps, default and endpoint high-alert percentages, wave continuation, and death/retry cleanup. |
| Terrain | Keep the two sectors at `Encounters/Overwatch/Endless/West` and `East`, each with a `Ground` and `Air` marker container. Keep Overwatch's original `Ground` and `Air` markers for its opening encounter. On each spawn prefab, use **Patrol Route** to pick the waypoint container. Older markers can still use the relative `metadata/route` NodePath. Use sight blockers on physics layer 8 and keep the connecting floor passable to ground enemies. Verify gates, both rooftops, and reachable shooter ledges. |
| Integration | Expose mode-local high-alert percentage and an awareness overlay toggle through developer Balance. Keep both controls behind the public build guard. Verify Stage and Arena, the two-rooftop final waves, no alert relays, and the last-enemy HUD hint. |

Verify a sighted enemy acquires, an occluded enemy investigates a stale location, a notified enemy sends nothing until it sees the player itself, and a high-alert patrol stays moving. Test closed gates, one-way ledges, blink behind cover, shielded melee, ranged cancellation, bomber commitment, and the last enemy in a large endless wave.

Godot 4.7.1 integration checks cleared the opening gates and verified consecutive shared-rooftop waves. Normal movement and sword inputs cleared the first encounter and awarded four coins. Wave 4 spawned four enemies per rooftop, with two high-alert enemies out of eight. The developer panel switched wave 5 to 100%, and Arena was checked at 0%. A physics fixture confirmed a report reached an ally through cover, never reached a third enemy by relaying, and let the first receiver send its own report after gaining direct sight. The layout smoke test traversed the full final ground route and reached all four new platforms.

## Ship an offline build and patch it online

| Lever | Shipping rule |
| --- | --- |
| Public build | Bundle both modes, all gameplay and art, the release balance presets, and the coin catalog. A fresh install can start a run, earn and spend coins, equip cosmetics, save, and replay without internet access. Use the same build for an offline install and an online-distributed release. |
| Developer balance | Run through the editor or choose **Windows Balance Tools** in [export_presets.cfg](export_presets.cfg). It adds `balance_tools` so trusted internal testers can use F2 and save local overrides. Choose **Windows Public** for players. It omits that feature and loads packaged settings regardless of any prior debug override file. Test it with both a fresh profile and an existing debug override. |
| What to patch | Update the bundled Stage and Arena presets for approved balance changes, package the shop catalog and sprite assets with content releases, and increment the app version when shipping changes. Keep stable IDs for owned cosmetics, hero selection and future store products. Document migrations when changing saved fields. |
| Online delivery | Publish versioned, signed release builds or platform depots over the chosen storefront or installer. Let it check for and apply updates between sessions. Do not make an update check part of menu startup or gameplay. The last installed version must start with no network. Develop a first-party updater only after a distribution channel has been chosen. |
| Rollback | Keep the previous known-good build available. Ship a release candidate to an internal channel, confirm save compatibility, then promote it to public. If a patch regresses play, roll back the published build while retaining the user’s profile. Back up or migrate save data explicitly before a format change. |
| Paid offers | Keep offline coins and local custom cosmetics separate from paid entitlements. For future checkout, verify purchases through the chosen provider and cache confirmed entitlements for offline play. Use trusted pricing and ownership from that integration. |

For Windows, install the export templates matching the Godot editor version. In Project → Export, select **Windows Public**, choose **Export Project**, and clear **Export With Debug**. Send **Windows Balance Tools** builds only to internal testers. The user profile and custom PNGs are stored in `user://`, outside the executable and packaged data.

Before publishing, start the public release in airplane mode, check that both modes can start and retry, and buy and equip a coin cosmetic. Check that F2 and saved developer presets have no effect in the public build. Then install the candidate update over the last release, confirm the profile and cosmetics survive, and repeat the offline check. Record the public build version, preset changes, any migration, and the rollback version.
