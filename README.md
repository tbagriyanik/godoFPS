# yeniFPS

> 🇹🇷 **Türkçe** | 🇬🇧 **English** (aşağıya)

[![Godot 4.7.2 - Multi Platform Build](https://github.com/tbagriyanik/godoFPS/actions/workflows/build.yml/badge.svg?event=create)](https://github.com/tbagriyanik/godoFPS/actions/workflows/build.yml)

Godot 4.7 ile geliştirilen First Person Survival (FPS) oyunu. Terim, av, yapım, pişirme, yangın söndürme görevi, dron ve gün/gece döngüsü içerir.

---

# yeniFPS

First Person Survival (FPS) game developed with Godot 4.7. Features hunting, crafting, cooking, fire extinguishing mission, drone, and day/night cycle.

---

## 🇹🇷 Türkçe

### Özellikler

- **Oyuncu hareketi:** WASD hareket, zıplama, yerçekimi, fareyle kamera kontrolü, fare yakalama (captured mouse).
- **Silahlar:** Taş (1), Ok (2) ve Arbalet (3). Ok üretimi (K tuşu, odun harcar), şarjlı atış gücü. Ok ucunu 180° çevrildi, konik siyah kuyruk eklendi, saplanan yerden geri toplanabilir (1 saniye bekleme). Arbalet Barbar boss ödülüdür; sağ tık ile nişangâh zoom (FOV 45), daha düz ok uçuşu, Tacir Eren'e satılabilir (200 para).
- **Tacir Eren (Tüccar):** Haritada dolaşan gezgin tüccar; gece gizlenir, ara sıra başka yerde belirir. `[E]` ile açılan arayüzden eşyalar (ok, et, meyve, kurutulmuş/pişmiş et) para karşılığı satılır, para ile 3 seviyeli zırh alınır (%15 / %30 / %45 hasar azaltma) ve arbalet satılabilir.
- **Para & Zırh:** `money` ve `armor_level` sistemi; zırh seviyesi `take_damage`'da hasarı azaltır.
- **Envanter & Can:** Et, pişmiş et, kurutulmuş et, odun, ok, meyve, elma sayaçları; can çubuğu ve çanta çubuğu HUD'da. Meyve ye, et ye, iyileşme. Çanta kapasitesi 30, doluysa "Çanta dolu!" toast uyarısı.
- **Envanter Arayüzü:** Tab veya I tuşu ile açılır/kapanır (ESC de kapatır); kaynaklar (emoji simgeli), üretim butonları, yiyecek butonları, görev günlüğü (Yapılacaklar / Yapılanlar / Tümü filtreli checklist) ve ❌ Kapat butonu; oyunu duraklatır.
- **Menü & Ayarlar:** Başla / Devam Et, Ayarlar (hassasiyet, tam ekran, MSAA, sis, gölgeler, dil TR/EN), Çıkış, Oyunu Sıfırla. Tüm menülere ❌ Kapat butonu eklendi. Ayarlar `user://save.cfg` kaydedilir.
- **Dünya:** Prosedürel arazi (tepe, su, yol, ev), ağaçlar, kaya, çimen, bulutlar, hayvanlar (tavşan/kuş). Tavşanlar su içine girmez. Gece bazen yağmur yağabilir (yerde su damla efekti).
- **Gün / Gece Döngüsü:** `day_count`, `time_of_day`, ışık/ambient değişimi, gün etiketi. Gün döngüsü 8 saate çıkarıldı. Gece mavi ay ışığı.
- **Yangın Görevi:** Yangınlar spawn olur, dron su püskürterek söndürülür, tüm yangınlar söndüğünde görev tamamlanır, zamanlayıcıyla yeniden canlanır.
- **Dron:** `[E]` ile bin/çık, hareket, su beam (kendine sıkmaması için engellenmiş), batarya ve su barları, şarj podunda şarj/su dolumu. Kamera açısı iyileştirildi, çapraz işaret (crosshair) eklendi.
- **Kamp Ateşi / Pişirme:** Et ile iyileşme, kamp ateşi et pişirir. Pişirme sesi eklendi.
- **Ses Sistemi:** Yeme sesi, pişirme sesi (cızırtı + ding), kuş sesleri (kuşa yakınken), rüzgar ambient, su splash, daha fazla ayak sesi varyasyonu, toz efekti (taş yere çarptığında). Nesne alma (pop), atış (whoosh), al/sat (para), üretim (çekiç) sesleri eklendi; sesler Master bus üzerinden Ayarlar'daki ses seviyesini takip eder.
- **Köprü:** Eve yakın nehir üzerinde ahşap köprü (plank döşeme, korkuluk, ayaklar); iki ucu da arazinin gerçek yüksekliğine göre ölçülüp hafifçe gömülen eğimli rampalarla başlar — ilk adımda takılma olmaz.
- **Arazi & Su:** Arazi genel olarak yükseltildi ve su yatakları (nehir/göl) dışında karada su birikintisi oluşması engellendi.
- **Boss Geçişleri:** Tüm arena ışınlanmaları (mağara, Şirin Dayı, Gül Ana portalı, dönüş portalları) siyah fade geçişi yapar. Kamera boss arenasına ~55m yaklaştığında HUD kalabalığı gizlenir; sade arayüzde sadece can, çanta ve etkileşim kalır.
- **Checkpoint & Ölüm Menüsü:** Boss arenasına girmeden önce ana haritada checkpoint alınır (`user://checkpoint.cfg`); ana haritadayken de ~10 sn'de bir "son sağlam durum" checkpoint'i güncellenir. Ölünce menüde **Son Checkpoint'e Dön** ve **Son Kayıttan Devam** seçenekleri çıkar — ateş, su, düşme dahil her ölümde çalışır.
- **Gül Ana & Elma Görevi:** Haritanın köşesindeki külübede Nine Gül Ana; `[E]` ile konuşulur, 3 elma ister. Elmalar haritaya ve külübe çevresine serpilmiştir, `[E]` ile toplanır (çanta ağırlığı 0.4). 3 elma teslim edilince +50 can kazanılır, Gül Ana'nın yanındaki **mor taş portal** açılır ve kartal arenasına ışınlar. Kartal yenildikten sonra Gül Ana elma istemek yerine selamlaşır.
- **Seren (Küçük Kız):** Kartal yenince Gül Ana'nın külübesi içinde belirir; `[E]` ile diyalog açılır. Günde 1 kez **+10 canlık sağlık hediyesi** verir; oyuncu ona meyve/et hediye edebilir (her hediye +10 puan). Diyalog TR/EN desteklidir.
- **Tek Seferlik Boss Görevleri:** Ayı ve kartal görevleri tamamlandıktan sonra tekrar yapılamaz/tekrar ödül vermez; Şirin Dayı'nın günlük tavşan görevi günlük tekrar özelliğini korur.
- **Tam TR/EN Desteği:** Tüm menüler, HUD, görev listesi, NPC diyalogları, bildirimler, eşya isimleri ve hata/uyarı metinleri iki dilde; Ayarlar'dan anında değişir.
- **Sağ Tıkla Nesne Tutma:** RigidBody3D nesneleri (kutu, dron vb.) sağ tıkla tutulabilir ve sürüklenebilir.
- **Kapı:** Açılış yönü tersine çevrildi, metal kulp eklendi.
- **Lamba:** `[E]` ile aç/kapa (light_energy).
- **Sandık:** Eşya depolama, kapağı açılma/kapanma animasyonu.
- **Uyku:** Yatakla uyuma sonrası sağlık 100 olur.
- **Şirin Dayı & Günlük Görev:** Mağara girişindeki NPC'ye yaklaşınca günlük "3 tavşan avla" görevi verir (80 puan). Görevin tamamlandığı gün `save.cfg`'ye yazılır; aynı gün oyunu tekrar açınca görev yeniden istenmez, ertesi gün otomatik sıfırlanır. Toplam 3 tavşan öldürmek mağara geçidini açar (`boss_unlocked`). Görevler bitince Şirin Dayı'ya `[E]` ile arenaya ışınlanılır.
- **Boss Arenası – Barbar (Ayı):** Mağara geçidinden girilen arena; Barbar ayı oyuncuyla dövüşür (ok/taş hasarı, kafa üstünde isim + can etiketi). Yenilince ARBALET kazanılır ve arenaya rastgele parlayan ödül eşyaları (para, ok, et, meyve, can iksiri) saçılır — üzerine yürüyünce toplanır, çanta doluysa yerde kalır. Dönüş portalı arenaya giriş anında hazırdır; oyuncu istediği an ana haritaya dönebilir, portal arena içinde ekranda ok işaretiyle (`▼ Portal`) gösterilir. Görev tek seferliktir: boss yenildikten sonra Şirin Dayı arenaya tekrar ışınlamaz.
- **Gül Ana & Elma Görevi:** Haritanın köşesindeki külübede Nine Gül Ana; `[E]` ile konuşulur, 3 elma ister. Elmalar haritaya ve külübe çevresine serpilmiştir, `[E]` ile toplanır (çanta ağırlığı 0.4). 3 elma teslim edilince +50 can kazanılır ve Gül Ana'nın yanındaki **mor taş portal** açılır, kartal arenasına ışınlar. Kartal yenildikten sonra Gül Ana elma istemek yerine selamlaşır.
- **Boss Arenası – Kardo (Kartal):** Dağ platosu arenası; Kardo oyuncunun etrafında dairesel uçar, kanat çırpar, ara sıra üzerine dalar. Yenilince dağdaki kız kurtarılır, pembe dönüş portalı Gül Ana'nın külübesine döner. Görev tek seferliktir; sonraki girişlerde arena "temizlendi" bildirimi gösterir.
- **Kaydet / Yükle:** Oyuncu konumu, envanter (elma dahil), can, para, zırh, arbalet, dron durumu, gün, yangın durumları, tavşan/boss/kartal bayrakları, Şirin Dayı görev günü, dil ayarı `user://save.cfg` dosyasında saklanır.
- **HUD:** Can, çanta, yangın sayacı, gün, saat, puan, görev, etkileşim ipucu (`[E]`), pusula, dron ve portal yön okları (`▼`).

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
| 3 | Arbalet modu (sağ tık: zoom; arbalet ödül gerektirir) |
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
├── scripts/
│   ├── player.gd          # Oyuncu: hareket, atış, envanter, can, etkileşim, grab, ses
│   ├── inventory.gd       # Envanter / üretim / yeme arayüzü (Tab/I)
│   ├── menu.gd            # Ana menü, ayarlar, kayıt/yükle, dil seçimi
│   ├── world_gen.gd       # Arazi, yangınlar, gün/gece, görev, NPC'ler, boss arenaları, loot
│   ├── drone.gd           # Dron: hareket, su, batarya, şarj, crosshair
│   ├── fire.gd            # Yangın: söndürme, sıfırlama, etkileşim, sağlık hasarı
│   ├── animal.gd          # Hayvan davranışı (su kaçınma, kuş sesleri)
│   ├── apple.gd           # Elma: ağaçlarda toplanabilir meyve ([E])
│   ├── meat.gd            # Et pickup davranışı
│   ├── boss_bear.gd       # Barbar: ayı boss AI (hasar, ölüm, isim etiketi)
│   ├── eagle_boss.gd      # Kardo: kartal boss AI (daire uçuş, dalış, kanat animasyonu)
│   ├── gul_npc.gd         # Gül Ana: elma görevi NPC'si ([E] etkileşim)
│   ├── girl_npc.gd        # Seren: kartal sonrası külübedeki kız (diyalog, hediyeler)
│   ├── girl_ui.gd         # Seren diyalog arayüzü (sağlık hediyesi / yiyecek hediyesi)
│   ├── merchant.gd        # Tacir Eren: gezen tüccar AI (gece gizlenme, ışınlanma)
│   ├── trade_ui.gd        # Tüccar ticaret arayüzü (satış, zırh, arbalet)
│   ├── storage.gd         # Sandık depolama arayüzü (çantadan sandığa taşıma)
│   ├── basketball.gd      # Bahçe basketbol sahası (+2 puan)
│   ├── cooking_pot.gd     # Kamp ateşi / pişirme (pişirme sesi)
│   ├── door.gd            # Kapı: yön, kulp
│   ├── light_switch.gd    # Lamba: aç/kapa (light_energy)
│   ├── chest.gd           # Sandık: eşya depolama, kapak animasyonu
│   ├── bed.gd             # Yatak: uyuma, sağlık 100
│   ├── target.gd          # Hedef: hit_by_projectile parametre düzeltmesi
│   ├── sfx.gd             # Ses efektleri: yeme, pişirme, kuş, rüzgar, su splash, toz, ayak
│   ├── models.gd          # Taş vb. model yapıcı yardımcıları
│   └── LanguageManager.gd # TR/EN çeviri yöneticisi
├── shaders/               # bark / foliage / rock / wall / wet_patch / wood shader'ları
├── assets/                # ui_theme.tres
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
- **Weapons:** Stone (1), Bow (2) and Crossbow (3). Arrow crafting (K key, consumes wood), chargeable shot power. Arrow tip rotated 180°, conical black tail added, retrievable from where it stuck (1 second cooldown). The crossbow is Barbar's boss reward; right-click aim zoom (FOV 45), flatter arrow flight, sellable to Merchant Eren (200 coins).
- **Merchant Eren:** Wandering trader; hides at night, reappears elsewhere periodically. `[E]` opens a trade UI to sell items (arrows, meat, fruit, cooked/dried meat) for coins, buy 3 armor tiers (15% / 30% / 45% damage reduction) and sell the crossbow.
- **Coins & Armor:** `money` and `armor_level` system; armor level reduces damage in `take_damage`.
- **Inventory & Health:** Raw meat, cooked meat, dried meat, wood, arrow, fruit, apple counters; health bar and bag bar on HUD. Eat fruit, eat meat, heal. Bag capacity 30, "Bag full!" toast warning when full.
- **Inventory Interface:** Tab or I toggles it (ESC also closes); resources (emoji icons), crafting buttons, food buttons, quest journal (To Do / Done / All filterable checklist) and ❌ Close button; pauses the game.
- **Menu & Settings:** Start / Continue, Settings (sensitivity, fullscreen, MSAA, fog, shadows, language TR/EN), Quit, Reset Game. ❌ Close button added to all menus. Settings saved to `user://save.cfg`.
- **World:** Procedural terrain (hills, water, road, house), trees, rocks, grass, clouds, animals (rabbit/bird). Rabbits don't enter water. Night can bring rain (ground splash effect).
- **Day / Night Cycle:** `day_count`, `time_of_day`, light/ambient change, day label. Day cycle extended to 8 hours. Moonlight at night.
- **Fire Mission:** Fires spawn, extinguished by drone water spray, mission complete when all fires out, respawn with timer.
- **Drone:** `[E]` to enter/exit, movement, water spray (prevented from spraying itself), battery and water bars, charge/supply at charging pod. Camera angle improved, crosshair added.
- **Campfire / Cooking:** Heal with meat, campfire cooks meat. Cooking sound added.
- **Sound System:** Eating sound, cooking sound (sizzle + ding), bird chirps (when near birds), wind ambient, water splash, more footstep variations, dust effect (stone hits ground). Item pickup (pop), throw (whoosh), buy/sell (coin) and crafting (hammer) sounds added; all sounds follow the master volume setting.
- **Bridge:** Wooden bridge over the river near the house (plank deck, railings, posts); both ends use sloped ramps fitted to the real terrain height and slightly buried — no snag on the first step.
- **Terrain & Water:** Terrain raised overall and random puddles on dry land prevented (water only in river/lake beds).
- **Boss Transitions:** All arena teleports (cave, Sirin Dayi, Gul Ana portal, return portals) fade through black. When the camera gets within ~55m of a boss arena, HUD clutter hides; only health, bag and interact hint remain.
- **Checkpoint & Death Menu:** A checkpoint is taken on the main map right before entering a boss arena (`user://checkpoint.cfg`); while on the main map a "last healthy state" checkpoint also refreshes every ~10s. On death the menu offers **Return to Checkpoint** and **Continue from Last Save** — works for any death (fire, water, falls).
- **Granny Gul & Apple Quest:** Granny Gul lives in a hut in the map corner; `[E]` to talk, she asks for 3 apples. Apples are scattered on the map and around the hut, collected with `[E]` (bag weight 0.4). Handing in 3 apples gives +50 HP and a **purple stone portal** next to her hut opens, teleporting to the eagle arena. After the eagle is defeated, Granny Gul greets you instead of asking for apples.
- **Seren (Little Girl):** Appears inside Granny Gul's hut after the eagle is defeated; `[E]` opens a dialog. She gives a **+10 HP health gift once per day**; the player can give her fruit/meat as a gift (each gift +10 score). Dialog is TR/EN localized.
- **One-Time Boss Quests:** Bear and eagle quests cannot be repeated or farmed for rewards; Sirin Dayi's daily rabbit quest keeps its daily repeat.
- **Full TR/EN Support:** All menus, HUD, quest log, NPC dialogs, notices, item names and warning texts are localized; switching language in Settings applies instantly.
- **Right-Click Grab:** RigidBody3D objects (box, drone, etc.) can be grabbed and dragged with right-click.
- **Door:** Opening direction reversed, metal handle added.
- **Lamp:** `[E]` to toggle on/off (light_energy).
- **Chest:** Item storage, lid open/close animation.
- **Bed:** Sleep restores health to 100.
- **Sirin Dayi & Daily Quest:** The cave NPC gives a daily "hunt 3 rabbits" quest (80 pts). The completion day is saved to `save.cfg`; relaunching the same day won't re-ask the quest, and it resets the next day. Killing 3 rabbits total opens the cave passage (`boss_unlocked`). Once unlocked, press `[E]` on Sirin Dayi to teleport to the arena.
- **Boss Arena – Barbar (Bear):** Arena reached through the cave passage; Barbar fights the player (arrow/stone damage, name + HP label overhead). Defeating him grants the CROSSBOW and scatters random glowing loot (coins, arrows, meat, fruit, heal potions) — walk over to collect; full bag leaves items on the ground. The return portal is ready on arena entry, so the player can go back to the main map anytime; the portal is shown on screen with an arrow (`▼ Portal`). The quest is one-time: after victory Sirin Dayi no longer teleports you to the arena.
- **Granny Gul & Apple Quest:** Granny Gul lives in a hut in the map corner; `[E]` to talk, she asks for 3 apples. Apples are scattered on the map and around the hut, collected with `[E]` (bag weight 0.4). Handing in 3 apples gives +50 HP and a **purple stone portal** next to her hut opens, teleporting to the eagle arena. After the eagle is defeated, Granny Gul greets you instead of asking for apples.
- **Boss Arena – Kardo (Eagle):** Mountain plateau arena; Kardo circles the player, flaps wings and periodically dives. Defeating him saves the girl; a pink return portal takes you back to Granny Gul's hut. The quest is one-time; later entries show a "cleared" notice.
- **Save / Load:** Player position, inventory (incl. apples), health, coins, armor, crossbow, drone status, day, fire states, rabbit/boss/eagle flags, Sirin Dayi quest day, language setting saved to `user://save.cfg`.
- **HUD:** Health, bag, fire counter, day, clock, score, quest, interaction hint (`[E]`), compass, drone and portal direction arrows (`▼`).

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
| 3 | Crossbow mode (RMB: zoom; requires crossbow reward) |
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
├── scripts/player.gd              # Player: movement, shooting, inventory, health, grab, sound
├── scripts/inventory.gd           # Inventory / crafting / eating UI (Tab/I)
├── scripts/menu.gd                # Main menu, settings, save/load, language selection
├── scripts/world_gen.gd           # Terrain, fires, day/night, quest, animals, grass, rain, bird sounds
├── scripts/drone.gd               # Drone: movement, water, battery, charge, crosshair
├── scripts/fire.gd                # Fire: extinguish, reset, interaction, health damage
├── scripts/animal.gd              # Animal behavior (water avoidance, bird sounds)
├── scripts/apple.gd               # Apple: collectible red fruit ([E])
├── scripts/meat.gd                # Meat pickup behavior
├── scripts/boss_bear.gd           # Barbar: bear boss AI (damage, death, name label)
├── scripts/eagle_boss.gd          # Kardo: eagle boss AI (circle flight, dive, wing flap)
├── scripts/gul_npc.gd             # Granny Gul: apple quest NPC ([E] interact)
├── scripts/girl_npc.gd            # Seren: girl inside hut after eagle (dialog, gifts)
├── scripts/girl_ui.gd             # Seren dialog UI (health gift / food gift)
├── scripts/merchant.gd            # Merchant Eren: wandering trader AI (night hide, teleport)
├── scripts/trade_ui.gd            # Merchant trade UI (selling, armor, crossbow)
├── scripts/storage.gd             # Chest storage UI (move items bag <-> chest)
├── scripts/basketball.gd          # Backyard basketball court (+2 pts)
├── scripts/cooking_pot.gd         # Campfire / cooking (cooking sound)
├── scripts/door.gd                # Door: direction, handle
├── scripts/light_switch.gd        # Lamp: on/off (light_energy)
├── scripts/chest.gd               # Chest: item storage, lid animation
├── scripts/bed.gd                 # Bed: sleep, health 100
├── scripts/target.gd              # Target: hit_by_projectile parameter fix
├── scripts/sfx.gd                 # Sound effects: eating, cooking, bird, wind, water splash, dust, footsteps
├── scripts/models.gd              # Stone and other model helpers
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
