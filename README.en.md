# godoFPS v2.4

[![Godot](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Android%20%7C%20Web-informational)](https://tbagriyanik.github.io/godoFPS/)
[![Languages](https://img.shields.io/badge/Languages-TR%20%7C%20EN-blue)](#)
[![Release](https://img.shields.io/badge/Release-v2.4-orange)](#-recent-updates)

> [🇹🇷 Türkçe](README.tr.md) | 🇬🇧 **English**

First Person Survival (FPS) game developed with **Godot 4.8**. Features hunting, crafting, cooking, fire extinguishing mission, drone, waterfall, and day/night cycle.

🎬 **[![Watch the gameplay video / Oyun videosunu izle](https://img.youtube.com/vi/yoYfmKZLxdI/maxresdefault.jpg)](https://youtu.be/yoYfmKZLxdI)**

---

## 🇬🇧 English

## Latest Build

- **Status:** ✅ Success (example)
- **Workflow:** Godot 4.8.0-rc3 - Multi Platform Build
- **Platforms:** Android, Linux, Windows, macOS, Web
- **Play in browser:** 🌐 https://tbagriyanik.github.io/godoFPS/ — the Web build is automatically deployed to GitHub Pages on every `main`/`master` push
- **Release:** When all platform builds succeed, the workflow automatically creates a release on the `releases` page (files: `godoFPS-windows.exe`, `godoFPS-windows.pck`, `godoFPS-linux.x86_64`, `godoFPS-linux.pck`, `godoFPS-macos.zip`, `godoFPS-android.apk`, `godoFPS-web.zip`).

### Platform Test Notes (2026-12-13)

Recent manual runs found the following runtime issues, even though the exports completed:

| Platform | Observation | Status |
|---|---|---|
| Web | Icons render incorrectly or appear broken. | Open |
| Android | Terrain renders black. | Open |
| Windows | Ground/terrain is missing, so objects fall below the world. | Open |

These findings are also recorded in [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md). Until the fixes are verified, a successful export/build must not be treated as a successful runtime test on every platform.

### Recent Updates
- 🏷️ **v2.4:** Game version bumped to 2.4; added a detailed turtle model, independent persisted poison states, and improved water interactions.
- 🏷️ **v2.3:** Mushroom poisoning, farm state persistence, animal rest behavior, new sound effects, SVG item icons and language/dialogue fixes; version bumped to 2.3 (including the main-menu version label and the app version).
- 🍄 **Mushroom Poisoning:** Wild mushrooms gathered in the wild apply a 60-second poison to the player (warning toast + poison screen effect); Granny Gul and Sirin Dayi dialogues updated accordingly.
- 🌾 **Farm Save State:** Plot plant/grow/harvest state is now written to `save.cfg`; fields restore to their last state after reload, and animals eating crops is also persisted.
- 💤 **Animal Resting:** Animals wandering on grass occasionally lie down and rest; night speed multiplier and water-edge stopping behavior improved.
- 🔊 **New Sound Effects:** Added water-pour, milking, feeding and UI click sounds; farm task now plays audio, water and wind shaders improved, and dropped items float on water with a wave effect.
- 🎨 **SVG Item Icons:** Inventory, chest, trade and cooking UIs now use custom SVG texture icons instead of emoji; quest notifications are colored by message content instead of emoji.
- 🛏️ **Sleep & Notifications:** Bed sleeping is gated by a `can_sleep` check (shows a warning when not allowed); the notification box moved to the bottom-right corner.
- 🏷️ **v2.1:** Water-wave and dog improvements plus city adjustments (traffic, pedestrians and vehicles); version bumped to 2.1 (including the main-menu version label and the app version).
- 🏷️ **v2.0:** Rabbit quest state (`rabbit_quest_given`, `rabbit_quest_done`, `rabbit_count`) is now persisted across save/load, keeping the quest and cave-unlock flow consistent after relaunch.
- 🐾 **Animal Models & Farm Dog:** Added more scale detail to the snake and shell plates to the turtle, plus a collar and back marking to the dog. The farm dog now stays within the farm perimeter even while following its owner.
- **Weapon Models:** Improved the bow's recurve limbs and leather grip, the crossbow's rail/trigger/sight/bolt details, and the pickaxe's wooden handle and metal head.
- ⚡ **Loading & Build Optimization:** `exclude_filter` now strips tests, tools, docs and editor-side addon files from every export preset; GDScripts are packed as binary tokens. Bird/music/water loops are generated on `WorkerThreadPool`; city and mine scenes are preloaded via threaded loading; `models.gd` shares primitive meshes; world building is spread across frames and the loading screen waits for the real `world_ready` signal.
- 🌿 **Nature Pack:** Added bushes, pines (layered cones + trunk + collision), shoreline reeds, lily pads and blooms, mushrooms under trees, fallen logs and fireflies visible only at night — all MultiMesh + visibility range. Ground placement uses `_ground_y_low`; grass/flowers/stones/trees no longer float on slopes.
- 🦗 **Night Ambience:** A cricket loop plays on the Ambient bus at night (off by day); fireflies also only glow after dark.
- 📦 **Drop Items:** The `⇩` button on an inventory item drops 1 on click, or the whole stack after a 0.45 s hold.
- 💧 **Water Interaction:** Being in water refills thirst automatically; feet count as wet while submerged and leave footprints for ~30 s after leaving.
- **Fire Respawn:** Extinguished fires respawn at safe random spots outside farm/crop/house/water/road areas.
- 🐇 **Night Animals:** Most rabbits hide at night; only a few keep wandering calmly, and fewer birds stay out overnight.
- 🗒️ **Fixes:** Quest-note text now sits flat on the board and is readable; the saved `fog=false` preference is no longer overwritten during world setup.
- 🏷️ **v1.7:** Major modular refactor — `player.gd` split into three modules (`player/player_interaction.gd`, `player/player_inventory.gd`, `player/weapon_system.gd`); world systems extracted into dedicated scripts (`world/world_builder.gd`, `world/arena_manager.gd`, `world/day_night_cycle.gd`, `world/npc_manager.gd`, `world/quest_system.gd`); improved bark/foliage/rock/wood/water shaders (incl. wind animation); added `lore_note.gd`; web build steps fixed; general optimizations.
- 🐻🦅 **Boss Enrage Phase:** Barbar and Kardo enrage at 50% HP — Barbar gains speed and a new long-range "swipe" attack; Kardo orbits faster/lower, dives more often and harder, and can re-dive immediately after recovering. Both bosses' eyes glow red.
- **Bow Draw & Bolt Ammo:** Holding LMB with the bow draws the string — a fill bar appears and the bowstring pulls back; full draw is powerful and flat, half draw is weak and arc-heavy. The crossbow now fires rare **bolts** (metallic model) instead of arrows; bolts come from Barbar/Kardo kills, rare arena loot, and the Merchant (×5 for 100).
- 🎒 **Slotted Bag:** 24 slots; each item type occupies `ceil(count/20)` slots per stack of 20. Inventory shows a "Slots: x/24" indicator, stack info in tooltips, and a sort selector (definition / name / quantity); chest and trade transfers respect slot capacity.
- 🔊 **Audio Buses:** Separate **Music / SFX / Ambient** buses under Master; Settings has independent sliders for music, effects, and ambient. Birds/wind/rain/waterfall/water/bugs/fire run on the Ambient channel.
- 🏷️ **v1.6:** Web export added (GitHub Actions + release `godoFPS-web.zip`), mine weapon keys fixed, pickaxe model vertical with pointed tip, spider bite poison (green screen, 60s timer), fog lightened, first launch starts with Low graphics quality.
- **Farming & Chests:** Added potato (`🥔`), corn (`🌽`), and meal (`🍲`) icons to the Tab menu; all items can now be stored in and retrieved from chests. Farm plots were lowered into the ground so you can walk in without jumping. Harvesting a ready plot now auto-replants the seed in the same interaction — no second `E` press needed.
- 🎒 **Bag & Pickups:** When the bag is full, ground items (meat, apples, arrows, etc.) cannot be picked up and remain on the ground.
- 💧 **Survival Warnings:** Added on-screen warnings explaining why health is dropping (hunger, thirst, or underwater) and how to fix it.
- ⚙️ **Settings & HUD:** Added margins to all settings tabs and made advanced settings open by default. Removed the redundant text label above the compass.
- ⛏️ **Mine Fixes:** Weapon keys (1/2/3) now work inside the mine with HUD visible; pickaxe model is vertical with a pointed tip; spider bite applies red health damage and poison (green screen effect, 60-second timer, death if time runs out; poison clears when returning to the main map).
- 🌫️ **Fog:** Fog is lighter and starts farther away in the main map, city, and settings so it no longer darkens the view.
- ⚙️ **First Launch:** The game now starts with Low graphics quality by default; saved settings are kept on later launches.
- 🏷️ **v1.8:** Right-click object grab (_update_grab call added, hold-to-hold), injury effect (red vignette + camera shake), health bar updated every frame while underwater, K key arrow crafting (craft_arrows), GitHub Actions upgraded to Godot 4.8.0-rc3, apple weight made consistent at 0.4, Seren daily health/food gift added to save/load, detay.md updated to Godot 4.8.
- 🏷️ **v1.9:** Sky and day/night cycle overhaul (SkySystem), surface-specific footstep sounds (grass, stone, wood, metal, snow, concrete), Terrain3D integration (GDExtension terrain system), dynamic sky on all maps (main, city, mine, model_showcase).

### Features

- 🏃 **Player Movement:** WASD movement, jump, gravity, mouse camera control, captured mouse.
- 🔫 **Weapons:** Stone (1), Bow (2) and Crossbow (3). Arrow crafting (K key, consumes wood). Holding LMB with the bow charges the draw: the string pulls back and a fill bar fills; full draw is the most powerful/flatest shot, half draw is weak and arcing. Arrow tip rotated 180°, conical black tail added, retrievable from where it stuck (0.2 second cooldown). The crossbow is Barbar's enemy reward and fires rare **bolt** ammo (not arrows); right-click aim zoom (FOV 45), flatter flight, sellable to Merchant Eren (200 coins).
- **Merchant Eren:** Wandering trader; hides at night, reappears elsewhere periodically. `[E]` opens a trade UI to sell items (arrows, bolts, meat, fruit, cooked/dried meat) for coins, buy 3 armor tiers (15% / 30% / 45% damage reduction), sell the crossbow, and **buy bolts ×5 / 100**.
- 🛡️ **Coins & Armor:** `money`, `armor_level` and `armor_durability` system; armor level reduces damage in `take_damage`, durability decreases as it takes hits. Broken armor (durability 0) can be repurchased at the same tier as a repair; durability is saved to the config file.
- 🎒 **Inventory & Health:** Raw meat, cooked meat, dried meat, wood, arrow, bolt, fruit, apple, potato, corn, meal counters; **24-slot bag** (20 items per stack per slot) plus weight capacity — both limit pickups. Health bar and bag bar on HUD. Eat fruit, eat meat, heal — food can now be eaten even at full health to restore hunger. "Bag full!" toast when full.
- 📦 **Inventory Interface:** Tab or I toggles it (ESC also closes); "Slots: x/24" indicator, stack info in tooltips, sort selector (definition order / name / quantity), resources (emoji icons), crafting buttons, food buttons, quest journal (To Do / Done / All filterable checklist) and ❌ Close button; pauses the game. Double-click moves items to a chest; hotbar slots 4-9 keep assignments, empty assigned slots show dimmed.
- ⚙️ **Menu & Settings:** Start / Continue, Settings (sensitivity, fullscreen, MSAA, fog, shadows, **audio: master + music/SFX/ambient channels**, language TR/EN), Quit, Reset Game. ❌ Close button added to all menus. Settings saved to `user://save.cfg`.
- 🌍 **World:** Procedural terrain (hills, water, road, house), trees and pines, bushes, rocks, grass, flowers, reeds, lily pads, mushrooms, logs, clouds, animals (rabbit/bird), bugs (butterfly/bee), underwater seaweed and night fireflies. Rabbits don't enter water; animals that go 30 cm below the surface drown. Night can bring rain (ground splash effect).
- 💧 **Water & Waterfall:** Pond and river (with bridge); the river's northern source pours down the mountains as a waterfall — flowing water curtain, source stream, foam and splash particles. Seaweed grows underwater; flowers only spawn on dry land.
- ⛰️ **Mountains:** Map-edge mountain bands are colored green → rock gray → snow white at the peaks.
- 🌙 **Day / Night Cycle:** `day_count`, `time_of_day`, light/ambient change, day label. Day cycle extended to 8 hours. Moonlight at night.
- **Fire Mission:** Fires spawn, extinguished by drone water spray, mission complete when all fires out, respawn with timer.
- 🚁 **Drone:** `[E]` to enter/exit, movement, water spray (prevented from spraying itself), battery and water bars, charge/supply at charging pod. Camera angle improved, crosshair added.
- **Campfire / Cooking:** Heal with meat, campfire cooks meat. Cooking sound added.
- 🔊 **Sound System:** `Music` / `SFX` / `Ambient` bus separation — music, effects, and ambient (birds, wind, rain, waterfall, water, bugs, fire) play on separate channels with independent Settings sliders. Eating sound, cooking sound (sizzle + ding), bird chirps (when near birds), bug buzz (3D positional), wind ambient, water splash, waterfall roar, more footstep variations, dust effect (stone hits ground). Item pickup (pop), throw (whoosh), buy/sell (coin) and crafting (hammer) sounds added.
- 🌉 **Bridge:** Wooden bridge over the river near the house (plank deck, railings, posts); both ends use sloped ramps fitted to the real terrain height and slightly buried — no snag on the first step.
- 🗺️ **Terrain & Water:** Terrain raised overall and random puddles on dry land prevented (water only in river/lake beds).
- 👹 **Düşman Transitions:** All arena teleports (cave, Sirin Dayi, Gul Ana portal, return portals) fade through black. When the camera gets within ~55m of a düşman arena, HUD clutter hides; only health, bag and interact hint remain.
- 💾 **Checkpoint & Death Menu:** A checkpoint is taken on the main map right before entering a düşman arena (`user://checkpoint.cfg`); while on the main map a "last healthy state" checkpoint also refreshes every ~10s. On death the menu offers **Return to Checkpoint** and **Continue from Last Save** — works for any death (fire, water, falls).
- 👵 **Granny Gul & Apple Quest:** Granny Gul lives in a hut in the map corner; `[E]` to talk, she asks for 3 apples. Apples are scattered on the map and around the hut, collected with `[E]` (bag weight 0.4). Handing in 3 apples gives +50 HP and a **purple stone portal** next to her hut opens, teleporting to the eagle arena. After the eagle is defeated, Granny Gul greets you instead of asking for apples. **Fixed order:** apple quest → portal → eagle defeated → Seren appears and becomes interactable.
- 👧 **Seren (Little Girl):** Appears inside Granny Gul's hut after the eagle is defeated; `[E]` opens a dialog with a multi-line chat (Chat button). She gives a **+10 HP health gift once per day**; the player can give her fruit/meat as a gift (each gift +10 score). Dialog is TR/EN localized.
- 😠 **NPC Anger Reaction:** Shooting an arrow or throwing a stone at an NPC (Merchant, Granny Gul, Seren, Sirin Dayi) shows a red `!` warning and blocks interaction for ~20 seconds; they return to normal afterwards.
- 🏆 **One-Time Düşman Quests:** Defeat the Bear, Defeat the Eagle quests cannot be repeated or farmed for rewards; Sirin Dayi's daily rabbit quest keeps its daily repeat.
- 🌐 **Full TR/EN Support:** All menus, HUD, quest log, NPC dialogs, notices, item names and warning texts are localized; switching language in Settings applies instantly.
- 🖱️ **Right-Click Grab:** RigidBody3D objects (box, drone, etc.) can be grabbed and dragged with right-click.
- 🚪 **Door:** Opening direction reversed, metal handle added.
- 💡 **Lamp:** `[E]` to toggle on/off (light_energy).
- 📦 **Chest:** Item storage, lid open/close animation.
- 🛏️ **Bed:** Sleep restores health to 100; sleep duration is random between 4-8 hours (crop growth advances by the same amount).
- **Meat Spoilage:** Raw meat spoils and is removed from the inventory if not cooked, eaten or sold within 24 in-game hours; each piece is tracked from its own pickup time and a "N meat spoiled!" notice appears. Cooked/dried meat never spoils.
- 🐕 **Farm Dog:** A guard dog patrols the perimeter around the farm and crop fields — it never enters the fenced yard or field soil. It chases away rabbits within 7 m to keep them out of crops and barks to scare rabbits within 15 m. Immune to stones, arrows and drone water hits; stops, faces the player and wags its tail when the player comes within 4 m.
- 🧭 **NPC Pathfinding:** Walking NPCs (Merchant Eren, Seren) no longer clip through walls or tree trunks; they run sphere queries covering their body volume ahead and steer around obstacles. Teleport/wander targets inside obstacles (inside walls, tree trunks, etc.) are rejected.
- 🏙️ **City World:** A separate city scene reachable from the main map; grid street network, houses, shop, parks, street lamps, a balloon-popping booth, cats/dogs/seagulls and pedestrians on fixed routes, plus **realistic moving traffic** — cars and a bus drive on right-hand lanes around the blocks, slow down at corners, brake for pedestrians and other vehicles, and some vehicles stay parked at the curbs. Pedestrians walk at varied speeds, pause briefly at waypoints, and avoid bumping into each other. A 10-coin travel fee is charged on return.
- 🎨 **Standard UI Metrics:** All code-built windows (inventory, chest, trade, dialog, Seren, city menu) share the same padding/spacing values via `UITheme`.
- 🐇 **Sirin Dayi & Daily Quest:** The cave NPC gives a daily "kill 3 spiders" quest (80 pts). The completion day is saved to `save.cfg`; relaunching the same day won't re-ask the quest, and it resets the next day. Killing 3 spiders total opens the cave passage (`boss_unlocked`). Once unlocked, press `[E]` on Sirin Dayi to teleport to the arena.
- 🐻 **Düşman Arena – Barbar (Bear):** Arena reached through the cave passage; Barbar fights the player (arrow/stone damage, name + HP label overhead). **Enrage at 50% HP:** speed and damage rise, attack cooldown shrinks, a long-range "swipe" attack is added, eyes glow red. Defeating him grants the CROSSBOW + 6 bolts and scatters random glowing loot (coins, arrows, rare bolts, meat, fruit, heal potions, **weapon upgrade crystals**) — walk over to collect; full bag leaves items on the ground. The return portal is ready on arena entry, so the player can go back to the main map anytime; the portal is shown on screen with an arrow (`▼ Portal`). The quest is one-time: after victory Sirin Dayi no longer teleports you to the arena.
- 🦅 **Düşman Arena – Kardo (Eagle):** Mountain plateau arena; Kardo circles the player, flaps wings and periodically dives. The eagle only fights inside its own arena — while the player is outside it hovers at its spawn point and never chases or attacks on the main map. **Enrage at 50% HP:** it orbits faster and lower, dives more often and harder, and can re-dive immediately after recovering; eyes glow red. Defeating him saves the girl, grants +4 bolts, and a pink return portal takes you back to Granny Gul's hut. The quest is one-time; later entries show a "cleared" notice.
- 💾 **Save / Load:** Player position, inventory (incl. apples and **bolts**), health, coins, armor, crossbow, **weapon upgrade levels**, drone status, day, fire states, rabbit/düşman/eagle flags, Sirin Dayi quest day, farm crop state (planting/growth/harvest), language and per-channel volume settings saved to `user://save.cfg`.
- 🗺️ **Corner Minimap:** `V` key toggles a small radar always visible in the bottom-left corner, over the compass. The player dot in the center shows facing direction; farm, Granny Gul, merchant, portal and live bosses (red) are marked as POI indicators. North arrow (`K`) at the top.
- 🎵 **Dynamic Music:** Different music loops play for daytime (melodic), night (low/ambient) and boss arena (aggressive/percussive). Music automatically changes with a smooth crossfade when the player enters a boss arena or night falls.
- 📋 **Completed Quests Log:** In the inventory (Tab/I) → **Level** tab, under "Completed Quests", all previously completed quests and the day they were finished are listed. Written to the save file and preserved across game restarts.
- 🐺 **Düşman Variants:** Gray **wolves** (5 HP, 10 damage) and **wild dogs** (4 HP, 7 damage) roam the woods; they wander passively by day and chase and bite the player at night. Mine spiders now spawn as **normal / fast / brute** variants — fast ones are agile with low HP, brutes are slow with 8 HP and 16 damage; mixed spider groups also appear in the overworld.
- 💥 **Hit Feedback:** Hitting a fleshy enemy with an arrow, stone or pickaxe triggers a brief **hit-stop** (0.055 s), red **blood particles** and **camera shake**. Shake strength respects the camera-shake setting and repeated hits are throttled by a 90 ms guard.
- 🔧 **Weapon Upgrades:** Merchant Eren sells five upgrade levels each for stone, arrow and crossbow (80/150/280/450/700 💰). Each level adds **12%** damage (max +60%); crossbow upgrades require the crossbow to be unlocked. Rare **upgrade crystals** can also drop from arena loot. Levels are saved to the save file.
- 📥 **Loading Screen:** First launch shows a progress loading screen driven by real frame-spread world building + threaded scene preloading; the bar waits until the world is fully ready before opening the main menu. Returning launches go straight to the menu.
- 📊 **HUD:** Health, bag, fire counter, day, clock, score, quest (top-left, 2nd line), interaction hint (`[E]`), compass, drone and portal direction arrows (`▼`).

![Splash Screen](ekranSplash.png)

### Controls

| Key | Action |
|-----|--------|
| WASD | Move |
| Space | Jump |
| Mouse movement | Camera / look |
| Left click | Shoot / water spray (in drone) / throw ball |
| Right click | Grab / drag object / release |
| E | Interact (object / drone / campfire / lamp / chest / NPC) |
| 1 | Stone mode |
| 2 | Bow mode (bow visible in hand; hold LMB = draw) |
| 3 | Crossbow mode (RMB: zoom; requires crossbow reward) |
| — | Arrow crafting is in the inventory (Tab/I → Craft) |
| — | Eating fruit is in the inventory (Tab/I → Food) |
| Tab / I | Open / close inventory |
| V | Toggle corner minimap |
| Esc | Open / continue menu |

In drone: Q / Space up, Z / C / Shift down.

### Requirements

- Godot 4.8.x (4.x series)
- Editor plugins: `addons/godot_ai` (Godot AI / MCP), `addons/godot_omni` (Godot MCP Omni)
- Python 3.11–3.14 + `uv` (for MCP server, godot_ai requirement)

### Installation & Running

1. Clone / download the repository.
2. Open `D:\godot\oyun\yeni\yeniFPS` folder as a project in Godot editor.
3. Enable **Godot AI** and **Godot MCP Omni** plugins in **Project > Project Settings > Plugins**.
4. Main scene `res://main.tscn` is already set (`run/main_scene` in `project.godot`).
5. Start the game with the **Play** button in the editor (or `project_run(mode="main")` MCP command).

### Web Build

The game can be exported and played in a web browser (WebGL 2.0 required — Chrome, Firefox, or Edge recommended).

#### Export from Godot Editor
1. Open the project in Godot 4.8.0-rc3.
2. Go to **Project > Export**.
3. Select the **Web** preset.
4. Click **Export** and choose `build/Web/index.html` as the output file.

#### Export from Command Line
```powershell
# From the project folder
.\Godot_v4.8.0-rc3_win64.exe --headless --path . --export-release "Web" build/Web/index.html
```

#### Run Locally
You must serve the files over HTTP — opening `index.html` directly via `file://` will not work because of WASM/CORS restrictions.

```powershell
cd build/Web
python -m http.server 8000
```

Then open: `http://localhost:8000/build/Web/index.html`

#### GitHub Actions
The workflow builds Web automatically on every push to `main`/`master`, publishes `godoFPS-web.zip` to the **Releases** page, and deploys the build to **GitHub Pages** — play it live at https://tbagriyanik.github.io/godoFPS/. To self-host, download the zip, extract it, and serve the folder as shown above.

### Windows Build

The Windows export produces two files: `Game.exe` (the Godot runtime) and `Game.pck` (the packed game data). Both are required to run the game.

#### Download from GitHub Releases
1. Go to the **Releases** page on GitHub.
2. Download the latest release assets:
   - `godoFPS-windows.exe` → rename to `Game.exe`
   - `godoFPS-windows.pck` → rename to `Game.pck`
3. Place both files in the same folder.
4. Double-click `Game.exe` to run the game.

The `.pck` file contains all game resources (scenes, scripts, shaders, audio). The `.exe` loads it automatically when both files are side by side.

#### Export from Godot Editor
1. Open the project in Godot 4.8.0-rc3.
2. Go to **Project > Export**.
3. Select the **Windows Desktop** preset.
4. Click **Export** and choose `build/Windows/Game.exe`.
5. The `Game.pck` is generated automatically next to the `.exe`.

#### Export from Command Line
```powershell
# From the project folder
.\Godot_v4.8.0-rc3_win64.exe --headless --path . --export-release "Windows Desktop" build/Windows/Game.exe
```

#### GitHub Actions
The workflow builds Windows automatically on every push to `main`/`master` and publishes `godoFPS-windows.exe` and `godoFPS.pck` to the **Releases** page.

### QA / Regression

See [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) for the test flow after changes. MCP smoke flow (editor_state → project_run → logs_read → editor_screenshot → project_manage stop) and manual regression checklist are summarized there.

### License

This project is open source; for educational and game development purposes.

---

[🇹🇷 Bu dosyayı Türkçe oku](README.tr.md)
