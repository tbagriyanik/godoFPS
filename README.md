# godoFPS v3.1

[![Godot](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Version](https://img.shields.io/badge/version-3.1-orange)](https://github.com/tbagriyanik/godoFPS/releases)
[![Platforms](https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Android%20%7C%20Web-informational)](https://tbagriyanik.github.io/godoFPS/)
[![Languages](https://img.shields.io/badge/languages-TR%20%7C%20EN-blue)](#documentation)

> First-person survival game built with Godot 4.8.

Play the current Web build: **<https://tbagriyanik.github.io/godoFPS/>**

![godoFPS splash screen](ekranSplash.png)

## Overview

godoFPS combines exploration, survival, quests, combat, crafting, farming, and simulation systems in a procedural 3D world. The main map connects to a city, a mine, and two boss arenas.

### Main systems

- Explore a procedural landscape with hills, rivers, a waterfall, a farm, wildlife, weather, and a day/night cycle.
- Use the stone, bow, and crossbow; charge bow shots and manage rare bolt ammunition.
- Complete Granny Gul's apple quest and Sirin Dayi's daily spider quest.
- Fight Barbar the bear and Kardo the eagle, each with a 50% health enrage phase.
- Farm crops, cook and dry food, trade with Merchant Eren, and upgrade weapons and armor.
- Extinguish fires with the drone while managing its battery and water supply.
- Save progress, settings, quest state, farm state, poison state, and world state locally.
- Switch the complete UI, HUD, quests, notices, and dialogue between Turkish and English.

### City simulation

- Explore a living city with moving cars, buses, and sidewalk pedestrians.
- Vehicles avoid collisions, brake for pedestrians, use night headlights, brake lights, reverse lights, and turn signals.
- Traffic-aware vehicles never reverse or make U-turns; a dedicated traffic brain handles car following, traffic lights, right-of-way at unsigned junctions, and emergency vehicle priority.
- Pedestrians yield to nearby vehicles and can stop to exchange short bilingual conversations.
- Pedestrians and city animals keep individual routes and personalities, steer around one another, and vehicles also yield to animals.
- With AI set to Automatic or On, the configured Ollama model periodically suggests bounded goals for small groups of pedestrians, animals, and drivers. Local behavior continues if Ollama is unavailable; safety and navigation remain game-controlled.
- The city bus has a detailed low-poly body, passenger doors, divided windows, mirrors, roof equipment, and an LED destination board.

## What's new in v3.1

- **Sword:** The swing now goes to the left and is faster and snappier. Sword hits on Cave, Gül, Şirin, Merchant, and Barbar characters trigger the same alert and nudge as stone and arrow hits.
- **Stone from rocks:** Press `E` on a big rock to collect stone. Trees give only wood and fruit. Thrown stones now collide with and push city vehicles.
- **Dropped items:** Dropped items are thrown ahead of you onto safe ground and cannot be picked up for 2 seconds, so they are not grabbed again immediately.
- **Discovery sites:** Discovery sites are disabled and no longer appear on the map.
- **Character conversations:** Characters keep their personality, remember previous chats, and continue conversations naturally. They speak as real people, and phone chats follow the same rule.
- **Translations:** Base construction, crafting, door, secret area, loading, and drone-only treasure messages are now available in both Turkish and English.
- **Reworked city traffic:** Vehicles never reverse or U-turn. A new `city_traffic_brain.gd` handles intelligent driver following (IDM), stop lines and traffic lights, right-of-way at unsigned junctions, and siren priority; collisions are prevented with swept-box checks and dynamic following distance. Congestion simply brakes.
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

## What's new in v3.0

- **Bag weight fixed:** Every bag item now uses the same weight table as the inventory. Stone (3 kg each) is part of the inventory list, so it is visible and can be dropped. The total weight and the bag bar both match the real contents, and the bag bar updates when capacity changes.
- **Merchant sell list:** Merchant Eren's sell list only shows items you hold more than one of.
- **City lighting:** Shadowed areas in the city have a minimum ambient light, so they no longer look too dark during the day.
- **Godot 4.8-stable:** The project and CI builds use Godot 4.8-stable. The macOS build downloads the `macos.arm64` package.
- **Stability fixes:** Several editor parse and type errors were fixed in base building, farm plots, discovery sites, the quick wheel, and quest code.
- **Save backup:** Saves are written with a backup copy, and loading falls back to the backup if the main file is damaged.
- **World seed:** The procedural world seed is saved, so a reloaded game generates the same map.
- **Interaction:** Interactions (NPCs, containers, pickups, portals) use one shared interaction path.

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

Some actions, including eating, cooking, trading, and storage, are available from the inventory or their in-world interfaces.

## Usage and gameplay

### Starting a session

1. Choose **Start** for a new run or **Continue** to load the latest save.
2. Use **Settings** to select Turkish or English, adjust mouse sensitivity, display options, and the separate music, SFX, and ambient volume levels.
3. Keep the HUD visible while learning the map: health, bag capacity, hunger, thirst, compass, active quest, and interaction prompts are shown during play.
4. Press `E` whenever an interaction prompt appears. Aim at the object or character first; the crosshair and prompt indicate the current target.

### First survival loop

Start by collecting wood, fruit, and meat near the house, and mine stone from big rocks with `E`. Open the inventory with `Tab` or `I` to check weight and the 24-slot limit. Eat food when hunger is low, drink or enter water to restore thirst, and cook raw meat at the campfire before it spoils. If the bag is full, dropped items stay in the world until space is available.

Craft arrows from wood with `K`, keep spare ammunition, and use the stone for early combat. Hold the left mouse button with the bow to charge a shot; a fully charged shot is stronger and flatter. The crossbow is unlocked later and uses bolts, which are limited and should be saved for difficult encounters.

### Quests and progression

Talk to nearby NPCs with `E` to receive objectives. Granny Gul's apple quest opens the route to the eagle arena. Sirin Dayi's daily spider quest unlocks the cave passage after enough spiders are defeated. Complete objectives, collect rewards, and use the minimap (`V`) and compass to find marked locations.

Before entering an arena, prepare food, ammunition, armor, and a healing plan. Bosses become more aggressive below 50% health. Return portals allow you to leave an arena, while checkpoints and the death menu provide recovery options after a failed attempt.

### World activities

- **Farm:** Plant and harvest crops; ready plots replant automatically. Crop growth advances while sleeping.
- **Trade:** Find Merchant Eren to sell resources, buy armor and bolts, and purchase weapon upgrades.
- **Drone mission:** Enter the drone with `E`, fly to fires, and use the water spray while watching battery and water bars. Refill at the charging pod.
- **City and mine:** Explore connected areas for new encounters, resources, and progression opportunities.
- **Day and night:** Plan travel and quests around visibility, animal behavior, weather, and NPC availability. Sleeping advances time and restores health.

### Saving and settings

Gameplay and settings are stored in `user://save.cfg`. The save includes player position, inventory, health, weapons, armor, quests, farm progress, world state, poison effects, language, audio levels, AI settings, and NPC chat memory. Use the menu's save/load flow and avoid closing the game while a save operation is in progress.

## Play and development

### Requirements

- Godot 4.8-stable (<https://github.com/godotengine/godot/releases/tag/4.8-stable>).
- A desktop renderer capable of running the Forward Plus project.
- For Web builds, a WebGL 2.0-capable browser such as Chrome, Firefox, or Edge.

### Run in the editor

1. Clone or download this repository.
2. Import the repository folder in Godot.
3. Open `main.tscn` or press **Play Project**.

The configured main scene is `res://main.tscn`. The project uses Jolt Physics and has the Dialogue Manager, Godot AI, and Godot Omni plugins enabled.

### Headless regression tests

Run the lightweight test suite without opening the game:

```powershell
Godot_v4.8-stable_win64.exe --headless --path . -s res://tests/run_tests.gd
```

The tests cover translation keys, save/load round trips, settings persistence, input binding labels, and player-state key consistency. A zero exit code means the checks passed.

Two repository checks also run in CI:

```powershell
python tools/check_fmt.py
python tools/check_keys.py
```

`check_fmt.py` checks formatting rules. `check_keys.py` verifies that translation strings use the same format placeholders in Turkish and English.

For editor and runtime smoke testing, follow [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md).

## Builds and downloads

Prebuilt packages are published on the [GitHub Releases](https://github.com/tbagriyanik/godoFPS/releases) page when the CI workflow completes. The workflow also deploys the Web build to GitHub Pages.

### Windows

The Windows export needs both files in the same directory:

- `godoFPS-windows.exe`
- `godoFPS-windows.pck`

To export locally from the project directory:

```powershell
.\Godot_v4.8-stable_win64.exe --headless --path . --export-release "Windows Desktop" build/Windows/Game.exe
```

### Web

Web exports must be served over HTTP; opening `index.html` directly with `file://` is not supported. For a local build:

```powershell
cd build\Web
python -m http.server 8000
```

Then open `http://localhost:8000`.

## Documentation

- [English README](README.en.md)
- [Türkçe README](README.tr.md)
- [QA and regression checklist](docs/QA_CHECKLIST.md)
- [Security policy](SECURITY.md)

## License

This project is open source and intended for education and game development. See the repository and asset licenses for the applicable terms.
