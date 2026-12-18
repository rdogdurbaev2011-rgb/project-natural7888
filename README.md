# Заброшенная школа horror escape

## Game concept

**Title:** Заброшенная школа horror escape (Abandoned School Horror Escape)  
**Genre:** 3D first-person survival horror / escape game (Godot 4.7, Jolt Physics, Forward Plus)

Explore a dark, fog-covered abandoned multi-floor school at night with a flashlight while evading a relentless AI pursuer—either a classic 2D Nextbot (`СУЩНОСТЬ`) or an articulated 3D `FREDBEAR`. In Escape mode, collect five randomly placed keys to unlock the courtyard exit gate and escape, or test how long you can survive in Endless mode.

## Current progress

- [x] First-person player controller with Source-style movement, sprint, stamina, crouch-stealth, jumping/auto-bhop, ledge-vaulting, flashlight, and camera bob/shake (`scripts/player_controller.gd`)
- [x] Procedural abandoned school building with courtyard, interior rooms, flickering lamps, and navigation waypoints (`scripts/school_world_builder.gd`, `scripts/flicker_lamp.gd`)
- [x] Two playable pursuers: classic 2D billboard Nextbot with glitch shader and 3D articulated Fredbear with custom animations (`scripts/nextbot.gd`, `scripts/fredbear_3d.gd`)
- [x] AI state machine with Patrol, Investigate (triggered by player noise), and Chase states, plus line-of-sight checks affected by crouching and flashlight state (`scripts/nextbot.gd`)
- [x] Interactive hinged doors that both the player and the AI can open, including aggressive slamming when recently closed by the player (`scripts/door.gd`)
- [x] Escape mode objective loop: five randomized key pickups, progressive AI speed escalation, and an unlockable courtyard exit gate (`scripts/key_pickup.gd`, `scripts/exit_gate.gd`, `scripts/main.gd`)
- [x] Endless survival mode and Normal/Nightmare difficulty selection (`scripts/game_settings.gd`, `scripts/main.gd`)
- [x] Full HUD and menu flow with main menu, pause menu, end screen, VHS/dread vignette proximity effects, jumpscare sequences, and saved settings/records (`scripts/hud_and_menus.gd`, `scripts/game_settings.gd`)
- [ ] **Partial:** Audio system — ambient night loop, footsteps, door SFX, key pickup, gate unlock, heartbeat, and jumpscare audio work, but spatial sound occlusion behind walls and additional environmental SFX are not yet added
- [ ] **Partial:** Localization — in-game UI and prompts are currently in Russian only; English language support has not been implemented
- [ ] Hiding spots (e.g., interactive lockers or closets) to break line of sight during chases
- [ ] Additional school maps or difficulty modifiers (such as limited flashlight battery)
- [ ] Automated build/export presets and standalone desktop builds

## Prototype screenshots

![Main menu overlooking the abandoned school courtyard at night](screenshots/screenshot-1.png)
*Main menu view showing the fog-covered abandoned school facade, mode/monster/difficulty selectors, and player records.*

![First-person gameplay inside the abandoned school with flashlight and HUD](screenshots/screenshot-2.png)
*Active Escape mode gameplay displaying the flashlight beam, interactive environment, stamina/noise indicators, and key counter.*

## How one feature works

**Feature:** Noise-based AI hearing and investigation  
**File path:** `scripts/nextbot.gd`  
**Function:** `hear_noise(world_pos: Vector3, radius: float)`

- **What triggers it:** When the player sprints, jumps, lands, opens a door, toggles the flashlight while standing, or collects a key, `PlayerController._emit_noise()` emits the `noise_emitted` signal (`scripts/player_controller.gd`). `main.gd` catches it in `_on_player_noise_emitted()` and forwards the position and radius to `_nextbot.hear_noise(world_pos, radius)`.
- **How it works:** If the pursuer is active and `radius > 0.1`, it computes an effective hearing radius by multiplying the base noise radius by `ear_mult` (`1.22` for Fredbear, `1.0` for the classic Nextbot) and `floor_mult` (`0.86` if the vertical distance between player and pursuer exceeds `3.2` meters). If the player is within `eff_radius` and the AI is not currently chasing with active line of sight, the AI switches to `AIState.INVESTIGATE`, stores `world_pos` as `_investigate_pos`, sets `_investigate_timer = 7.0`, assigns `_nav_agent.target_position`, and emits `ai_alerted_by_sound`.
- **What the player sees:** While loud actions happen, the bottom-left noise indicator in the HUD turns orange or red with the audible range in meters (`ЗВУК: ГРОМКО!` / `ЗВУК: ОЧЕНЬ ГРОМКО!`). As the pursuer moves toward the sound and gets closer, the VHS noise overlay intensifies, the dread vignette closes in, the screen shakes with a pulsing heartbeat, and a red proximity warning appears showing the monster's distance.
- **Predicted effect of one specific change:** Changing `floor_mult` from `0.86` to `0.40` would cut the pursuer's hearing range through floors in half, making sprinting or slamming doors on a different floor far less likely to alert the monster and giving the player much safer vertical movement while gathering keys.

## Semester 2 roadmap

| Feature | Description | Priority |
| --- | --- | --- |
| Hiding spots (lockers/closets) | Add interactive lockers in classrooms and hallways so players can hide and wait out the pursuer when chased without relying only on speed. | High |
| Wall-aware audio occlusion | Attenuate and low-pass filter enemy loops, footsteps, and player noise behind walls and closed doors to improve stealth clarity and horror atmosphere. | High |
| English & Russian localization | Move all hard-coded UI labels, prompts, and banners into Godot translation files so players can switch between Russian and English in the main menu. | Medium |
| Flashlight battery mechanic | Introduce a limited battery bar with rechargeable or collectible batteries scattered around the school to add resource tension in Escape mode. | Medium |
| Second map & desktop exports | Design a second abandoned layout (e.g., basement/gymnasium wing expansion) and configure release export presets for macOS and Windows. | Low |
