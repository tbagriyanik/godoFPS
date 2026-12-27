# godoFPS v3.4

[![Godot](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Version](https://img.shields.io/badge/version-3.4-orange)](https://github.com/tbagriyanik/godoFPS/releases)
[![Platforms](https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Android%20%7C%20Web-informational)](https://tbagriyanik.github.io/godoFPS/)

> 🇬🇧 **English** | [🇹🇷 Türkçe](README.tr.md)

First-person survival game built with **Godot 4.8**. Explore a procedural world, complete quests, hunt and fight, farm, craft, trade, operate a water-spraying drone, and survive the day/night cycle.

**Play in browser:** <https://tbagriyanik.github.io/godoFPS/>

## Gameplay

- Procedural terrain with hills, rivers, a waterfall, roads, a house, wildlife, weather, and night ambience.
- Three weapons: stone, bow with charge-draw, and crossbow with rare bolts.
- Two boss arenas: Barbar the bear and Kardo the eagle. Both enrage at 50% health.
- Granny Gul's apple quest, Seren's gifts, and Sirin Dayi's repeatable daily spider quest.
- Farming, crop growth, auto-replanting, cooking, drying, meat spoilage, chests, and a 24-slot bag.
- Merchant Eren's trading, three armor tiers, and weapon upgrades.
- Drone fire-extinguishing mission with battery and water management.
- Checkpoints, death recovery, save/load, bilingual UI, and independent music/SFX/ambient volume controls.

### City simulation

- Explore a living city with moving cars, buses, and sidewalk pedestrians.
- Vehicles avoid collisions, brake for pedestrians, use night headlights, brake lights, reverse lights, and turn signals.
- Traffic-aware vehicles never reverse or make U-turns; a dedicated traffic brain handles car following, traffic lights, right-of-way at unsigned junctions, and emergency vehicle priority.
- Pedestrians yield to nearby vehicles and can stop to exchange short bilingual conversations.
- Pedestrians and city animals keep individual routes and personalities, steer around one another, and vehicles also yield to animals.
- With AI set to Automatic or On, the configured Ollama model periodically suggests bounded goals for small groups of pedestrians, animals, and drivers. Local behavior continues if Ollama is unavailable; safety and navigation remain game-controlled.
- The city bus has a detailed low-poly body, passenger doors, divided windows, mirrors, roof equipment, and an LED destination board.

## What's new in v3.4

- **New structures — floor, door, and window:** Base building gains three new pieces. The floor (4 wood, 2 stone) is a 3x3 m wooden-stone platform; the door (6 wood) swings open and closed on a hinge; the window (4 wood, 2 stone) is a wall with an opening semi-transparent glass pane. Placing a door or window over an existing wall automatically removes that wall.
- **Build improvements:** The placement ghost now rotates in 45° steps with `Q`/`E` or the mouse wheel. Walls auto-snap to the ends of nearby walls, and other structures can be placed on top of existing ones. The build panel moved to the left edge and the wheel cycles through structure types; in build mode, `E` rotates instead of interacting.
- **Structure editing:** Press `E` on an existing structure to reposition it. Editing costs no resources, canceling restores the original, and the structure is never lost even if an autosave fires mid-edit.
- **Build feedback:** The panel shows the cost as current / required, missing resources are highlighted in red, and failed placement attempts report what's missing via toast. Placed structures are written to disk immediately instead of waiting for the autosave interval.
- **Predator/prey animal relations:** A new `animal_relations.gd` table lets wolves, wild dogs, bears, snakes, cats, spiders, and seagulls hunt their natural prey; some species like dogs only chase without harming. Fighting animals show a lightning-bolt marker overhead, attack sounds are audible up close, and chasers give up after a while if they can't reach their target. Seagulls dive at crabs and ducks.
- **Farm animals:** Sheep walk to the farm's feed and water troughs on their own, pick the least crowded one, and slowly drain it. The guard dog waits at its outside-the-fence spot while the player is away.
- **Seren's farm assistance:** Starting base building sends Seren to the farm; she harvests ready crops and fills feed/water troughs without taking food from your bag, then returns home before night.
- **Seren's dog interactions:** New dialogue options let you feed the guard dog an apple or meat, pet it, or call it back to the farm.
- **Build input and cursor:** While the build panel is open, mouse and keyboard input is consumed so clicks do not trigger gameplay actions; selecting a structure type closes the panel. `Z`/`C` cycle structure types; when placing or editing, the cursor is visible and the ghost follows the mouse, and exiting build mode recaptures the pointer.
- **Mine spiders:** Spiders now detect water and fire hazards ahead and pick safe alternative directions; alarm behavior and a combat marker were added.
- **Save system expansion:** Three save slots are selectable via a menu button, each with its own save and backup file. The house door position, room/attic light brightness, campfire states, drone battery/water, and all chest contents are now saved and restored. Returning from the city or mine no longer overwrites fresh state with a stale disk save. The healing tonic now also cures poison.
- **Menu extras:** The settings menu shows an FPS counter; while the build panel is open, `Esc` only closes the panel instead of opening the pause menu.

## What's new in v3.1

- **Sword:** The swing now goes to the left and is faster and snappier. Sword hits on Cave, Gül, Şirin, Merchant, and Barbar characters trigger the same alert and nudge as stone and arrow hits.
- **Stone from rocks:** Press `E` on a big rock to collect stone. Trees give only wood and fruit. Thrown stones now collide with and push city vehicles.
- **Dropped items:** Dropped items are thrown ahead of you onto safe ground and cannot be picked up for 2 seconds, so they are not grabbed again immediately.
- **Discovery sites:** Discovery sites are disabled and no longer appear on the map.
- **Character conversations:** Characters keep their personality, remember previous chats, and continue conversations naturally. They speak as real people, and phone chats follow the same rule.
- **Translations:** Base construction, crafting, door, secret area, loading, and drone-only treasure messages are now available in both Turkish and English.
- **Reworked city traffic:** Vehicles never reverse or U-turn. A new `city_traffic_brain.gd` handles intelligent driver following (IDM), stop lines and traffic lights, first-come-first-served priority at unsigned junctions (random tie-break for simultaneous arrivals), and siren priority; collisions are prevented with swept-box checks and dynamic following distance. Congestion simply brakes.
- **Pedestrians on foot:** Pedestrians no longer take taxis or teleport — they run or sprint to distant targets. Player pushes, fleeing, and bench returns move them smoothly instead of snapping, and bench sitting no longer teleports them.
- **Sidewalk & park chats:** Pedestrians near each other can now stop and chat on sidewalks and in the park — including bench sitters and resting pedestrians, who are the most willing to strike up a conversation. Passing traffic no longer blocks chat starts; only a vehicle right next to them does.
- **Merchant Eren:** No longer vanishes and reappears elsewhere. He walks and runs around the map during the day, hides in place at night, and resumes at the same spot at dawn; hazard zones (water, fire, farm) are exited by walking, not teleporting.
- **Guard dog recall:** Press `R` to whistle the dog back from patrol or chase (a new whistle sound plays). It ignores the farm boundary, follows you anywhere, and crosses rivers via the bridge — running to you instead of teleporting. It still bites nearby threats.
- **Bridge crossings:** NPCs, animals, and the merchant now walk on the bridge deck and ramps (`_walk_height`), so they can cross the river instead of being blocked by water.
- **Cave NPC:** Walks visibly to his night spot at a fixed speed with a walking animation instead of sliding or snapping.
- **Natural NPC movement:** Merchants, Seren, the cave NPC, and city pedestrians no longer snap into turns or speed changes — they ease into walks, runs, stops, and U-turns with limited turn rate and acceleration (new `npc_locomotion.gd`), and walk-cycle playback speed is smoothed as well.
- **UI micro-animations:** New `ui_anim.gd` adds pop-in, shake, slide, and fade-out transitions across the main menu, settings, city pause menu, inventory, storage, trade, crafting/build UI, NPC dialogue, girl UI, phone, AI dialogue, map overlay (`M`), and the quick wheel.
- **Quick wheel:** The last sector is always **Cancel**, a dim backdrop fades in, and the wheel animates open/closed.
- **Cleanup:** Removed the unused `npc_poison` keybind; UI icons and NPC models now load through `ResourceLoader`, fixing icons in exported builds.

## Latest updates (v3.5)

### Seren's farm helper improvements
- **Higher carry capacity:** Seren can carry up to 20 items total (potatoes + corn + milk).
- **Crop harvest:** Seren collects potatoes and corn from ready plots herself (2 items per trip).
- **Milk pail:** Seren fills the milk pail and carries the milk.
- **Home chest delivery:** When her carry load exceeds 8 items or the day ends, she walks home and empties her goods into the chest inside the house.
- **Door handling:** Seren opens the house door when entering and closes it when leaving; she also opens and closes the farm fence gate for trips in and out.

### Sheep feeding thresholds
- **50% rule:** Sheep ignore feed and water troughs while their fill level is above 50%.
- **Auto task release:** Sheep drop the feed/water task automatically once the level reaches 50%.

### Building system fixes
- **Door cost fixed:** The door now costs 6 wood only — the iron requirement has been removed, so the placement ghost stays green.
- **No iron resource:** The game currently has no iron ore; iron gear is crafted from wood and bolts at the blacksmith.

### Build menu controls
- **Place:** `Enter` or left click to confirm.
- **Cancel:** `Esc`, right click, or left click while the panel is open.
- **Rotate:** `Q`/`E` or mouse wheel.
- **Cycle type:** `Z`/`C` or mouse wheel.
- **Edit mode:** `B` to re-position an existing structure.

### Structure costs
| Structure | Cost | Unlock level |
| --- | --- | --- |
| Wall | 5 wood | 1 |
| Floor | 4 wood, 2 stone | 1 |
| Door | 6 wood | 1 |
| Window | 4 wood, 2 stone | 1 |
| Roof | 8 wood | 1 |
| Chest | 10 wood | 2 |
| Bed | 12 wood | 2 |
| Defense tower | 15 wood, 10 stone | 3 |
| Workbench | 10 wood, 5 stone | 3 |
| Furnace | 15 stone, 10 wood | 3 |
| Blacksmith | 20 stone, 10 wood | 4 |

## Recent Development Updates

- **Build mode feedback:** The build panel now shows resource cost as current / required. Missing resources are highlighted in red, the placement ghost turns red when resources are insufficient, and placement attempts report missing resources via toast.
- **Night threat warning:** A HUD countdown appears 45 in-game minutes before night. During the night it shows attack status and whether the player is inside a safe zone (near campfire / outside / no active fire).
- **First-minute guide:** Added a small HUD checklist for new players: collect wood → light a campfire → cook meat → place your first build. Steps are completed automatically from current game state.
- **Color-independent interaction highlight:** In addition to the color tint, highlighted targets now show a ◆ E marker, outline, and subtle bob/scale animation.
- **Drone mission feedback:** The drone HUD shows active fire count and extinguished fire count; extinguishing a fire gives short reward/feedback.
- **Ollama chat UX:** NPC chat now shows a Typing... state, timeout/connection failure explanation, and setup guidance when Ollama/model is not ready (including ollama pull <model>).
- **Save safety:** Added 3 save slots, slot-based save/backup files, slot selection in the menu, and an autosave notification.
- **Performance (first pass):** Added distance-based LOD/throttling for far vehicles and animals while preserving movement by applying accumulated delta.

## What's new in v3.3

- **City traffic deadlock fixes:** Vehicles now detect occupied intersections and stop for crossing traffic instead of entering blindly. Intersection wait times out after 4 seconds so opposing vehicles don't block each other indefinitely. Stuck detection triggers earlier (0.5 s) and works even without smart routing — vehicles reverse safely when behind is clear. Overtaking is disabled at intersections to prevent lockups.
- **Fruit spawn balance:** Trees now drop 8 apples instead of 24 so fruit doesn't pile up excessively.
- **Sword vs. crates:** Knockback when hitting crates and physics objects with the sword is reduced (light 3.0→1.5, heavy 7.5→3.5; heavy upward impulse 3.0→1.2), so boxes no longer fly across the map.
- **Tree collision:** Tree trunk collision radius increased (0.28→0.5 m) so trees are reliably pickable for wood and fruit.
- **Off-city life simulation:** NPCs continue their daily routines, hunger, energy, social relationships, and gossip while the player is outside the city. State transfers in/out on city entry/exit.
- **In-city weapon wheel:** Mouse-wheel weapon switching is disabled inside the city (steering wheel only) and works normally outside.

## What's new in v3.0

- **Bag weight fixed:** Every bag item uses the same weight table as the inventory. Stone (3 kg each) is part of the inventory list, so it is visible and can be dropped. The total weight and bag bar match the real contents, and the bar updates when capacity changes.
- **Merchant sell list:** Merchant Eren's sell list only shows items you hold more than one of.
- **City lighting:** Shadowed city areas have a minimum ambient light, so they no longer look too dark during the day.
- **Godot 4.8-stable:** The project and CI builds use Godot 4.8-stable. The macOS build downloads the `macos.arm64` package.
- **Stability fixes:** Editor parse and type errors were fixed in base building, farm plots, discovery sites, the quick wheel, and quest code.
- **Save backup:** Saves are written with a backup copy; loading falls back to the backup if the main file is damaged.
- **World seed:** The procedural world seed is saved, so a reloaded game generates the same map.
- **Interaction:** NPCs, containers, pickups, and portals use one shared interaction path.

## What's new in v2.6

- **Smart city traffic & rerouting:** Vehicles detect traffic jams, reverse safely when clear behind, and reroute to less congested side streets across the 3x3 city grid.
- **Vehicle lights:** Cars and buses now feature night-aware headlights (with a `SpotLight3D` beam), brake/stop lights, reverse lights, and blinking turn signals.
  Imported cars use their original lamp surfaces for these effects; signals and reverse lights illuminate portions of those surfaces.
- **Improved city bus:** Rebuilt low-poly bus model with transit livery, panoramic windshield, wipers, `01 SEHIR` LED destination board, side mirrors, passenger doors, divided windows, and roof AC units.
- **Pedestrian & driver chat:** Nearby city pedestrians stop, face each other, and exchange short bilingual (TR/EN) `Label3D` speech bubbles; pedestrians also yield to close vehicles, and drivers show brief bubbles when yielding or rerouting.

## What's new in v2.5

- **Character AI:** Chat freely with Granny Gul, Sirin Dayi, Merchant Eren, Seren, and the city guide via the **Talk with AI** option in their dialogue menus. Story dialogue, quest assignment, and rewards keep using the classic flow.
- **Local model (Ollama):** Chat uses an [Ollama](https://ollama.com/) server running on your computer. In **Settings > NPC Artificial Intelligence** you can choose the mode (Automatic, On, Off), the model (`qwen3:4b`, `qwen3.5:4b`, `deepseek-r1:8b`, `llama-3.1-swallow-8b`), and whether replies are read aloud.
- **NPC memory:** Each character remembers its last 12 messages with you. Game state (bag, health, day, active quest, story progress) is passed as context; characters never give items, money, or quests through chat.
- **Spider counter:** Spiders killed in the mine now count toward the main world counter, so the three spider kills needed to open the bear arena also progress inside the mine.
- **New audio:** Music and ambience use CC0-licensed sources from OpenGameArt. Footstep, door, bird, dog, and pickup sounds were added, and the drone has its own motor sound.
- **Interface:** Menu and HUD icons are SVG-based. The mouse cursor stays visible while menus, dialogue, and the AI panel are open.

### Setting up AI chat

1. Install and start [Ollama](https://ollama.com/). The default address is `http://127.0.0.1:11434`.
2. Download the model you want, for example `ollama pull qwen3:4b`.
3. In the game, open **Settings > NPC Artificial Intelligence**, set the mode to **Automatic** or **On**, and choose the model.
4. Talk to a character, select **Talk with AI**, then type a question or click a suggested one. Close the panel with `Esc`.

If Ollama is not running or the model is not installed, the panel shows an error and the rest of the game continues with classic dialogue. In **Off** mode, Merchant Eren's menu returns to the classic "Chat" option. The Ollama address can be changed with the `ai_url` key in the `[settings]` section of `user://save.cfg`.

## Controls

| Input | Action |
| --- | --- |
| `WASD` | Move |
| Mouse | Look |
| `Space` | Jump |
| `E` | Interact, collect, open, or enter/exit the drone |
| `1` / `2` / `3` | Select stone, bow, or crossbow |
| Left mouse button | Attack; hold with the bow to charge |
| Right mouse button | Aim with ranged weapons; grab and drag physics objects |
| `Tab` / `I` | Open or close inventory |
| `K` | Craft arrows |
| `R` | Call the guard dog |
| `M` | Toggle the full-screen map |
| `V` | Toggle the minimap |
| `Esc` | Close the current interface |

## Usage and gameplay

### Starting a session

1. Choose **Start** for a new run or **Continue** to load the latest save.
2. Use **Settings** to choose Turkish or English, adjust mouse sensitivity and display options, and set independent music, SFX, and ambient volume levels.
3. Read the HUD while playing: health, bag capacity, hunger, thirst, compass, active quest, and interaction prompts are shown during play.
4. Press `E` when an interaction prompt appears. Aim at the object or character first; the crosshair and prompt identify the current target.

### First survival loop

Collect wood, fruit, and meat near the house, and mine stone from big rocks with `E`. Open the inventory with `Tab` or `I` to check weight and the 24-slot limit. Eat when hungry, drink or enter water to restore thirst, and cook raw meat at the campfire before it spoils. When the bag is full, dropped items remain in the world until space is available.

Craft arrows from wood with `K`, keep spare ammunition, and use the stone for early combat. Hold the left mouse button with the bow to charge a shot; a fully charged shot is stronger and flatter. The crossbow unlocks later and uses limited bolts, so save them for difficult encounters.

### Quests and progression

Talk to nearby NPCs with `E` to receive objectives. Granny Gul's apple quest opens the route to the eagle arena. Sirin Dayi's daily spider quest unlocks the cave passage after enough spiders are defeated. Complete objectives, collect rewards, and use the minimap (`V`) and compass to find marked locations.

Before entering an arena, prepare food, ammunition, armor, and a healing plan. Bosses become more aggressive below 50% health. Return portals let you leave an arena, while checkpoints and the death menu provide recovery options after a failed attempt.

### World activities

- **Farm:** Plant and harvest crops; ready plots replant automatically. Crop growth advances while sleeping.
- **Trade:** Find Merchant Eren to sell resources, buy armor and bolts, and purchase weapon upgrades.
- **Drone mission:** Enter the drone with `E`, fly to fires, and use the water spray while watching the battery and water bars. Refill at the charging pod.
- **City and mine:** Explore connected areas for new encounters, resources, and progression opportunities.
- **Day and night:** Plan travel and quests around visibility, animal behavior, weather, and NPC availability. Sleeping advances time and restores health.
- **Base building:** Press `B` to place walls, roofs, chests, beds, defense towers, workbenches, furnaces, and blacksmith stations. Each structure has a material cost.
- **Gold mine:** The maze-style mine has treasure chests (250 gold each) and spiders in normal, fast, and brute variants.
- **Phone and story:** Open the phone with `T`. Lore notes are collected in the world; the lore cache appears after 3 notes are found.
- **Wildlife threats:** Wolves and wild dogs chase the player at night, so keep weapons and armor ready after dark.

### Saving and settings

Gameplay and settings are stored in `user://save.cfg`. The save includes player position, inventory, health, weapons, armor, quests, farm progress, world state, poison effects, language, audio levels, AI settings, and NPC chat memory. Use the menu's save/load flow and avoid closing the game while a save operation is in progress.

## Run from source

### Requirements

- Godot 4.8.
- A desktop renderer compatible with the Forward Plus project.
- WebGL 2.0 for browser builds.

Import the repository in Godot and press **Play Project**. The configured main scene is `res://main.tscn`. The project uses Jolt Physics and includes Dialogue Manager, Godot AI, and Godot Omni integrations.

### Headless tests

```powershell
Godot_v4.8-stable_win64.exe --headless --path . -s res://tests/run_tests.gd
```

This checks translation keys, save/load round trips, settings persistence, and player-state key consistency. See [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) for the full editor, runtime, and manual regression flow.

## Export

The GitHub Actions workflow builds Windows, Linux, macOS, Android, and Web packages. Successful Web builds are deployed to GitHub Pages, and release assets are published on [GitHub Releases](https://github.com/tbagriyanik/godoFPS/releases).

### Windows

The Windows build requires `godoFPS-windows.exe` and `godoFPS-windows.pck` in the same directory:

```powershell
.\Godot_v4.8-stable_win64.exe --headless --path . --export-release "Windows Desktop" build/Windows/Game.exe
```

### Web

Serve Web exports over HTTP instead of opening them with `file://`:

```powershell
cd build\Web
python -m http.server 8000
```

Open `http://localhost:8000` in a WebGL 2.0-capable browser.

## Project documentation

- [Türkçe README](README.tr.md)
- [Root project README](README.md)
- [QA and regression checklist](docs/QA_CHECKLIST.md)
- [Security policy](SECURITY.md)

## License

This project is open source and intended for education and game development. Check the repository and asset licenses for applicable terms.
