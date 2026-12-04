# yeniFPS

> 🇹🇷 **Türkçe** | 🇬🇧 **English** (aşağıya)

Godot 4.7 ile geliştirilen First Person Survival (FPS) oyunu. Terim, av, yapım, pişirme, yangın söndürme görevi, dron ve gün/gece döngüsü içerir.

---

# yeniFPS

First Person Survival (FPS) game developed with Godot 4.7. Features hunting, crafting, cooking, fire extinguishing mission, drone, and day/night cycle.

---

## 🇹🇷 Türkçe

### Özellikler

- **Oyuncu hareketi:** WASD hareket, zıplama, yerçekimi, fareyle kamera kontrolü, fare yakalama (captured mouse).
- **Silahlar:** Taş (1) ve Ok (2). Ok üretimi (K tuşu, odun harcar), şarjlı atış gücü. Ok ucunu 180° çevrildi, konik siyah kuyruk eklendi, saplanan yerden geri toplanabilir (1 saniye bekleme).
- **Envanter & Can:** Et, pişmiş et, kurutulmuş et, odun, ok, meyve sayaçları; can çubuğu ve çanta çubuğu HUD'da. Meyve ye, et ye, iyileşme. Çanta kapasitesi 30, doluysa "Çanta dolu!" toast uyarısı.
- **Envanter Arayüzü:** Tab veya I tuşu; kaynaklar (emoji simgeli), üretim butonları, yiyecek butonları, ❌ Kapat butonu, oyunu duraklatır.
- **Menü & Ayarlar:** Başla / Devam Et, Ayarlar (hassasiyet, tam ekran, MSAA, sis, gölgeler, dil TR/EN), Çıkış, Oyunu Sıfırla. Tüm menülere ❌ Kapat butonu eklendi. Ayarlar `user://save.cfg` kaydedilir.
- **Dünya:** Prosedürel arazi (tepe, su, yol, ev), ağaçlar, kaya, çimen, bulutlar, hayvanlar (tavşan/kuş). Tavşanlar su içine girmez. Gece bazen yağmur yağabilir (yerde su damla efekti).
- **Gün / Gece Döngüsü:** `day_count`, `time_of_day`, ışık/ambient değişimi, gün etiketi. Gün döngüsü 8 saate çıkarıldı. Gece mavi ay ışığı.
- **Yangın Görevi:** Yangınlar spawn olur, dron su püskürterek söndürülür, tüm yangınlar söndüğünde görev tamamlanır, zamanlayıcıyla yeniden canlanır.
- **Dron:** `[E]` ile bin/çık, hareket, su beam (kendine sıkmaması için engellenmiş), batarya ve su barları, şarj podunda şarj/su dolumu. Kamera açısı iyileştirildi, çapraz işaret (crosshair) eklendi.
- **Kamp Ateşi / Pişirme:** Et ile iyileşme, kamp ateşi et pişirir. Pişirme sesi eklendi.
- **Ses Sistemi:** Yeme sesi, pişirme sesi, kuş sesleri (kuşa yakınken), rüzgar ambient, su splash, daha fazla ayak sesi varyasyonu, toz efekti (taş yere çarptığında).
- **Sağ Tıkla Nesne Tutma:** RigidBody3D nesneleri (kutu, dron vb.) sağ tıkla tutulabilir ve sürüklenebilir.
- **Kapı:** Açılış yönü tersine çevrildi, metal kulp eklendi.
- **Lamba:** `[E]` ile aç/kapa (light_energy).
- **Sandık:** Eşya depolama, kapağı açılma/kapanma animasyonu.
- **Uyku:** Yatakla uyuma sonrası sağlık 100 olur.
- **Kaydet / Yükle:** Oyuncu konumu, envanter, can, dron durumu, gün, yangın durumları, dil ayarı `user://save.cfg` dosyasında saklanır.
- **HUD:** Can, çanta, yangın sayacı, gün, puan, etkileşim ipucu (`[E]`), pusula.

![Ekran](ekran1.png)

### Kontroller

| Tuş | İşlem |
|-----|-------|
| WASD | Hareket |
| Space | Zıpla |
| Fare hareketi | Kamera / bakış |
| Sol tık | Atış / su püştürme (dron içindeyken) / top fırlatma |
| Sağ tık | Nesne tut / sürükle (grab) / bırak |
| E | Etkileşim (nesne / dron / kamp ateşi / lamba / sandık) |
| 1 | Taş modu |
| 2 | Ok modu (yay elinde görünür) |
| K | Ok üret (odun x1 → ok x3) |
| F | Meyve ye |
| Tab / I | Envanter aç/kapat |
| Esc | Menü aç / devam et |

Dron içindeyken: Q / Space yukarı, Z / C / Shift aşağı.

### Gereksinimler

- Godot 4.7.x (4.x serisi)
- Editör eklentileri: `addons/godot_ai` (Godot AI / MCP), `addons/godot_omni` (Godot MCP Omni)
- Python 3.11–3.14 + `uv` (MCP sunucusu için, godot_ai gereksinimi)

### Kurulum & Çalıştırma

1. Depoyu klonlayın / indirin.
2. Godot editörü ile `D:\godot\oyun\yeni\yeniFPS` klasörünü proje olarak açın.
3. **Project > Project Settings > Plugins** sayfasında **Godot AI** ve **Godot MCP Omni** eklentilerini etkinleştirin.
4. Ana sahnede `res://main.tscn` zaten ayarlı (`project.godot`'daki `run/main_scene`).
5. Oyunu başlatmak için editördeki **Play** düğmesini kullanın (veya `project_run(mode="main")` MCP komutu).

### Proje Yapısı

```
yeniFPS/
├── main.tscn              # Ana oyun sahnesi
├── player.gd              # Oyuncu: hareket, atış, envanter, can, etkileşim, grab, ses
├── inventory.gd           # Envanter / üretim / yeme arayüzü (Tab/I)
├── menu.gd                # Ana menü, ayarlar, kayıt/yükle, dil seçimi
├── world_gen.gd           # Arazi, yangınlar, gün/gece, görev, hayvanlar, çimen, yağmur, kuş sesleri
├── drone.gd               # Dron: hareket, su, batarya, şarj, crosshair
├── fire.gd                # Yangın: söndürme, sıfırlama, etkileşim, sağlık hasarı
├── animal.gd              # Hayvan davranışı (su kaçınma, kuş sesleri)
├── cooking_pot.gd         # Kamp ateşi / pişirme (pişirme sesi)
├── door.gd                # Kapı: yön, kulp
├── light_switch.gd        # Lamba: aç/kapa (light_energy)
├── chest.gd               # Sandık: eşya depolama, kapak animasyonu
├── bed.gd                 # Yatak: uyuma, sağlık 100
├── target.gd              # Hedef: hit_by_projectile parametre düzeltmesi
├── sfx.gd                 # Ses efektleri: yeme, pişirme, kuş, rüzgar, su splash, toz, ayak
├── models.gd              # Taş vb. model yapıcı yardımcıları
├── scripts/
│   └── LanguageManager.gd # TR/EN çeviri yöneticisi (autoload)
├── addons/
│   ├── godot_ai/          # Godot AI (MCP core) eklentisi
│   └── godot_omni/        # Godot MCP Omni eklentisi
├── docs/
│   └── QA_CHECKLIST.md    # QA / regresyon kontrol listesi
├── project.godot          # Proje ayarları (Godot 4.7, Forward Plus, Jolt)
├── icon.svg               # Proje ikonu
└── README.md
```

### QA / Regresyon

Değişiklikler sonrası test akışı için [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) dosyasına bakın. MCP smoke akışı (editor_state → project_run → logs_read → editor_screenshot → project_manage stop) ve manuel regresyon kontrol listesi burada toplanmıştır.

### Lisans

Bu proje açık kaynaklıdır; eğitim ve oyun geliştirme amaçlı kullanılabilir.

---

## 🇬🇧 English

### Features

- **Player Movement:** WASD movement, jump, gravity, mouse camera control, captured mouse.
- **Weapons:** Stone (1) and Bow (2). Arrow crafting (K key, consumes wood), chargeable shot power. Arrow tip rotated 180°, conical black tail added, retrievable from where it stuck (1 second cooldown).
- **Inventory & Health:** Raw meat, cooked meat, dried meat, wood, arrow, fruit counters; health bar and bag bar on HUD. Eat fruit, eat meat, heal. Bag capacity 30, "Bag full!" toast warning when full.
- **Inventory Interface:** Tab or I key; resources (emoji icons), crafting buttons, food buttons, ❌ Close button, pauses game.
- **Menu & Settings:** Start / Continue, Settings (sensitivity, fullscreen, MSAA, fog, shadows, language TR/EN), Quit, Reset Game. ❌ Close button added to all menus. Settings saved to `user://save.cfg`.
- **World:** Procedural terrain (hills, water, road, house), trees, rocks, grass, clouds, animals (rabbit/bird). Rabbits don't enter water. Night can bring rain (ground splash effect).
- **Day / Night Cycle:** `day_count`, `time_of_day`, light/ambient change, day label. Day cycle extended to 8 hours. Moonlight at night.
- **Fire Mission:** Fires spawn, extinguished by drone water spray, mission complete when all fires out, respawn with timer.
- **Drone:** `[E]` to enter/exit, movement, water spray (prevented from spraying itself), battery and water bars, charge/supply at charging pod. Camera angle improved, crosshair added.
- **Campfire / Cooking:** Heal with meat, campfire cooks meat. Cooking sound added.
- **Sound System:** Eating sound, cooking sound, bird chirps (when near birds), wind ambient, water splash, more footstep variations, dust effect (stone hits ground).
- **Right-Click Grab:** RigidBody3D objects (box, drone, etc.) can be grabbed and dragged with right-click.
- **Door:** Opening direction reversed, metal handle added.
- **Lamp:** `[E]` to toggle on/off (light_energy).
- **Chest:** Item storage, lid open/close animation.
- **Bed:** Sleep restores health to 100.
- **Save / Load:** Player position, inventory, health, drone status, day, fire states, language setting saved to `user://save.cfg`.
- **HUD:** Health, bag, fire counter, day, score, interaction hint (`[E]`), compass.

![Screenshot](ekran1.png)

### Controls

| Key | Action |
|-----|--------|
| WASD | Move |
| Space | Jump |
| Mouse movement | Camera / look |
| Left click | Shoot / water spray (in drone) / throw ball |
| Right click | Grab / drag object / release |
| E | Interact (object / drone / campfire / lamp / chest) |
| 1 | Stone mode |
| 2 | Bow mode (bow visible in hand) |
| K | Craft arrow (wood x1 → arrow x3) |
| F | Eat fruit |
| Tab / I | Open / close inventory |
| Esc | Open / continue menu |

In drone: Q / Space up, Z / C / Shift down.

### Requirements

- Godot 4.7.x (4.x series)
- Editor plugins: `addons/godot_ai` (Godot AI / MCP), `addons/godot_omni` (Godot MCP Omni)
- Python 3.11–3.14 + `uv` (for MCP server, godot_ai requirement)

### Installation & Running

1. Clone / download the repository.
2. Open `D:\godot\oyun\yeni\yeniFPS` folder as a project in Godot editor.
3. Enable **Godot AI** and **Godot MCP Omni** plugins in **Project > Project Settings > Plugins**.
4. Main scene `res://main.tscn` is already set (`run/main_scene` in `project.godot`).
5. Start the game with the **Play** button in the editor (or `project_run(mode="main")` MCP command).

### Project Structure

```
yeniFPS/
├── main.tscn              # Main game scene
├── player.gd              # Player: movement, shooting, inventory, health, grab, sound
├── inventory.gd           # Inventory / crafting / eating UI (Tab/I)
├── menu.gd                # Main menu, settings, save/load, language selection
├── world_gen.gd           # Terrain, fires, day/night, quest, animals, grass, rain, bird sounds
├── drone.gd               # Drone: movement, water, battery, charge, crosshair
├── fire.gd                # Fire: extinguish, reset, interaction, health damage
├── animal.gd              # Animal behavior (water avoidance, bird sounds)
├── cooking_pot.gd         # Campfire / cooking (cooking sound)
├── door.gd                # Door: direction, handle
├── light_switch.gd        # Lamp: on/off (light_energy)
├── chest.gd               # Chest: item storage, lid animation
├── bed.gd                 # Bed: sleep, health 100
├── target.gd              # Target: hit_by_projectile parameter fix
├── sfx.gd                 # Sound effects: eating, cooking, bird, wind, water splash, dust, footsteps
├── models.gd              # Stone and other model helpers
├── scripts/
│   └── LanguageManager.gd # TR/EN translation manager (autoload)
├── addons/
│   ├── godot_ai/          # Godot AI (MCP core) plugin
│   └── godot_omni/        # Godot MCP Omni plugin
├── docs/
│   └── QA_CHECKLIST.md    # QA / regression checklist
├── project.godot          # Project settings (Godot 4.7, Forward Plus, Jolt)
├── icon.svg               # Project icon
└── README.md
```

### QA / Regression

See [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) for the test flow after changes. MCP smoke flow (editor_state → project_run → logs_read → editor_screenshot → project_manage stop) and manual regression checklist are summarized here.

### License

This project is open source; for educational and game development purposes.
