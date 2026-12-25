# godoFPS — Detaylı Özellik Dokümantasyonu

Godot 4.8 ile geliştirilen birinci şahıs hayatta kalma (FPS) oyunu. Prosedürel arazi, avlanma, üretim, pişirme, ticaret, günlük görevler, iki boss arenası ve gün/gece döngüsü içerir.

---

## 1. Genel Bakış

- **Motor:** Godot 4.8 (Forward Plus render, Jolt fizik)
- **Ana sahne:** `res://main.tscn`
- **Dil:** Türkçe / İngilizce (`LanguageManager` merkezi çeviri)
- **Kayıt:** `user://save.cfg` (ConfigFile, `settings` + `state` bölümleri)

### Kod organizasyonu (modüler yapı)

`world_gen.gd` ve `player.gd` büyük refactor sonrası **host** dosyalardır: state değişkenleri, HUD referansları ve modül örneklemesi (`_ready` içinde `X.new(self)`) burada kalır. Taşınan fonksiyonlar için aynı isimli tek satırlık **wrapper**'lar eski API'yi korur — dışarıdan `world._show_notice(...)`, `player.collect_meat(...)` gibi çağrılar değişmeden çalışır.

- `scripts/world/` — dünya tarafı `RefCounted` modülleri:
  - `world_builder.gd` (`WorldBuilder`): arazi, su, köprü/şelale, ağaç/kaya/çimen, ev, çiftlik, şehir, maden/mağara yapıları, shader'lar
  - `quest_system.gd` (`QuestSystem`): görev havuzu, zincir görevler, seviye/ödül, tutorial + hikâye giriş sinematiği, notice'lar
  - `arena_manager.gd` (`ArenaManager`): boss arenaları, ışınlanma, dönüş portalları, arena loot, Şirin diyalog sonuçları
  - `day_night_cycle.gd` (`DayNightCycle`): gün/gece, güneş/ay, sis, yağmur, toz, kuş/rüzgâr sesleri
  - `npc_manager.gd` (`NpcManager`): NPC spawn'ları (Şirin, Gül Ana, tüccar, kız, mağara), diyalog tetikleyicileri, portal bakımı
- `scripts/player/` — oyuncu tarafı modülleri:
  - `weapon_system.gd` (`WeaponSystem`): silah modları, atış, ok/bolt, geri tepme, hit marker, crosshair
  - `player_inventory.gd` (`PlayerInventory`): çanta yük/slot hesabı, toplama, üretim, pişirme, hotbar, et bozulması
  - `player_interaction.gd` (`PlayerInteraction`): etkileşim ipuçları, `[E]` eylemleri, nesne tutma/bırakma, top atma

Bölme işlemi `tools/split_gd.py` + `tools/cfg_world.py` / `tools/cfg_player.py` ile yapıldı; config'ler hangi fonksiyonun hangi modüle gittiğini listeler.

---

## 2. Kontroller

| Tuş | İşlem |
|-----|-------|
| WASD | Hareket |
| Space | Zıpla |
| Fare | Kamera / bakış |
| Sol tık | Atış (taş/ok/arbalet) / su püskürtme (dron) / top fırlatma |
| Sağ tık | Nesne tut / sürükle / bırak (arbalet modunda: zoom) |
| E | Etkileşim (NPC, tüccar, eşyalar, dron, kamp ateşi, lamba, sandık, şarj pad) |
| 1 / 2 / 3 | Silah modu: Taş / Ok / Arbalet |
| K | Ok üret (odun x1 → ok x3) |
| F | Meyve ye |
| Tab / I | Envanter aç/kapat |
| T | Telefonu aç/kapat (mağara ve boss arenasinda devre dışı) |
| R | Bekçi köpeğini çağır (ıslık sesi; sınır yok, köprüden geçer, koşarak gelir) |
| M | Tam ekran harita (`map_overlay.gd`) |
| V | Mini harita göster/gizle |
| G | Hızlı eşya çarkı (son sektör her zaman İptal) |
| B | İnşaat modu |
| Esc | Menü aç / devam et |

Dron içindeyken: Q / Space yukarı, Z / C / Shift aşağı.

---

## 3. Silahlar

| Silah | Mod | Hasar | Not |
|-------|-----|-------|-----|
| Taş | 1 | düşük | Sınırsız, şarjlı atış |
| Ok (Yay) | 2 | çekişe bağlı | `arrow_count` tüketir, K ile üretilir; basılı tut = gerilim |
| Arbalet | 3 | yüksek | Boss Barbar ödülü; `bolt_count` tüketir, sağ tık zoom (FOV 45) |

- **Oklar:** Uca 180° çevrilmiş, konik siyah kuyruk; yere saplanır, 1.8m yaklaşıp 0.2 sn bekleme ile geri toplanır (`stuck_arrow` grubu).
- **Yay gerilimi:** Sol tık basılı tutulunca `charge_time` 1.1 sn'de dolar; kiriş (`_bow_string`) oyuncuya çekilir, crosshair altında yeşil→turuncu doluluk çubuğu (`DrawBar`) görünür. Tam çekiş: güç 55, yerçekimi 0.16, hasar ×1.55; yarım çekiş: güç ~18, ağır eğri, hasar ×0.5. Hasar `proj_damage_mult` meta'sı ile hedefe iletilir.
- **Bolt cephanesi:** Arbalet ok değil **bolt** harcar (`bolt_count`, ağırlık 0.3). Kaynaklar: Barbar öldürme +6, Kardo öldürme +4, arena loot (nadir, ağırlık 0.7), tacirden ×5/100. Bolt'lar metalik koyu model + mavi kuyruk; saplanınca geri toplanabilir.
- **Silah geçişi:** `1/2/3` tuşları veya mouse tekerleği; arbalet `has_crossbow` olmadan seçilemez.
- **Arbalet zoom:** Sağ tık basılı tutunca FOV 75 → 45'e lerp, fare hassasiyeti yarıya iner.
- **Silah yükseltmeleri:** `weapon_upgrades = {"stone": 0, "arrow": 0, "crossbow": 0}`, `WEAPON_UPGRADE_MAX = 5`, seviye başına `+%12` hasar (`weapon_damage_mult`). Tacir Eren'in satın alma sütununda fiyatlar `[80, 150, 280, 450, 700]`; arbalet yükseltmesi `has_crossbow` açılınca satılır. Arena loot'unda `upgrade` türü rastgele bir silaha +1 seviye verir. Seviyeler `GameSession.PLAYER_STATE_KEYS` ve `save.cfg` ile korunur.
- **Vuruş geri bildirimi:** Etli hedefe isabette (`_is_combat_flesh`) `_combat_hit_feedback` çağrılır: 90 ms korumalı 0.055 sn `Engine.time_scale = 0.08` hit-stop, `_hit_shake` ile kamera sarsıntısı ve `SFX.spawn_blood_particles` kan efekti. Taş/ok/kazma yolları aynı geri bildirimi kullanır.

---

## 4. Ekonomi: Para, Zırh, Ticaret

### Tacir Eren
- Haritada dolaşan `CharacterBody3D` tüccar; **gece olduğu yerde gizlenir**, sabah aynı noktadan yürüyerek devam eder — ışınlanma/kaybolma yok (`merchant.gd`). Uzak hedeflere koşar (5.2 m/s), su/ateş/çiftlik gibi yasak alanlardan yürüyerek çıkar; köprü üzerinden nehir geçebilir (`_walk_height`).
- Oyuncu `[E]` ile `trade_ui.gd` arayüzünü açar (oyun duraklar).
- **Yürüyüş animasyonu (eski, düz çalışan hali):** adım ritmi sabit frekanslıdır (`_walk_time`, 8.0 rad/sn). Ayaklar kalça pivotu/IK olmadan gövdeye bağlı düz kutulardır ve her adımda ileri-geri sallanır (`position.z = 0.08 ± 0.06·step`); bacaklar sabit kapsül olarak aşağı sarkar. Gövde salınımı (`_visual.position.y` / `rotation.z`) tüm modele uygulanır.
  - Ölçüm/önizleme sahneleri `tests/test_merchant.tscn` ve `tests/merchant_preview.tscn` hâlâ mevcuttur; ancak IK tabanlı kayma ölçümü artık geçerli değildir.

### Satış (çantadan)
| Eşya | Fiyat |
|------|-------|
| Ok | 2 |
| Bolt | 15 |
| Et | 4 |
| Meyve | 3 |
| Kurutulmuş et | 6 |
| Pişmiş et | 8 |
| Arbalet | 200 |

### Satın alma — Zırhlar
| Seviye | İsim | Fiyat | Hasar azaltma |
|--------|------|-------|----------------|
| 1 | Deri Zırh | 100 💰 | %15 |
| 2 | Demir Zırh | 250 💰 | %30 |
| 3 | Efsanevi Zırh | 500 💰 | %45 |

Zırh `player.take_damage` içinde `armor_level`'a göre hasarı azaltır. Alınan zırh seviyesi düşürülemez (sadece yükseltilir).

### Bolt satın alma
- Tacir'in "Zırhlar" sütununda **Bolt ×5 — 100** satırı; çanta kapasitesi/yuvası yetmezse buton kilitli.

---

## 5. Görevler ve NPC'ler

### Şirin Dayı (günlük örümcek görevi)
- Mağara girişindeki (`npc_manager.gd` → `_build_cave_npc`) NPC; oyuncu `cave_npc_area` yarıçapına girince görev verir.
- Görev: **"3 Örümcek Öldür"** — `spider_kill` event'i, hedef 3, ödül 80 puan.
- **Günlük kalıcılık:** `spider_quest_day` / `spider_quest_done_day` günlerini tutar; `save.cfg`'ye yazılır. Aynı gün oyunu kapatıp açınca NPC görevi tekrar vermez ("Selam, iyi avlar!"), ertesi gün `day_count` arttığı için görev yenilenir.
- **Arena erişimi:** Toplam 3 örümcek öldürmek (`spider_kills >= 3`) `boss_unlocked` açar → mağara geçidi mor ışıkla açılır. Şirin Dayı'ya `[E]` ile de arenaya ışınlanılabilir (sadece `boss_unlocked` iken).

### Gül Ana (elma görevi)
- Haritanın köşesindeki kulübede (`_build_gul_hut`) oturan nine; `[E]` → `gul_npc.gd` → `interact_with_player` → `_gul_interact`.
- İlk `[E]`: görev verilir (3 elma isteği). Sonraki `[E]`: `apple_count >= 3` ise 3 elma düşülür, `eagle_unlocked = true`, +50 can, pembe geçit ışığı yanar; yetersizse `notice.gul_need`.
- **Elmalar:** `_spawn_apple_pickups` — külübe çevresinde 4 + haritaya dağınık 8 elma; `[E]` ile toplanır (`apple.gd`, çanta ağırlığı 0.4).

---

## 6. Boss Arenaları

### Arenaya giriş / çıkış
- **Barbar arenası** (`ARENA_POS` = 800, -200, 800): mağara geçidi (`CavePassage`) veya Şirin Dayı `[E]` → ışınlanma + girişte +40 can.
- **Kardo arenası** (`EAGLE_ARENA_POS` = -800, -200, -800): Gül Ana külübesi önündeki geçit (`GulPassage`) → ışınlanma + girişte +40 can.
- **Dönüş portalları:** Arenaya giriş anında oluşturulur — oyuncu istediği an ana haritaya dönebilir (Barbar portalı mağaraya, Kardo portalı Gül Ana külübesine). Portallar dönen torus mesh + alan tetikleyicisi.
- **Portal oku:** Arena içinde HUD'da `▼ Portal (Xm)` etiketi portalin ekran konumunu takip eder (drone_arrow ile aynı projeksiyon). Boss bölgelerinde dron oku gizlenir (`_cam_in_boss_zone`).

### Barbar — Ayı Boss (`boss_bear.gd`)
- 80 can; oyuncuya yaklaşır, 2.7m menzilde 20 hasar, 1.5 sn cooldown, arena dışına çıkmaz.
- **Öfke fazı (%50 can):** hız 4.6→6.4, cooldown 1.5→0.85 sn, hasar 20→30; ayrıca menzil dışından uzun erimli "patis" saldırısı (~2.6-4 sn'de bir, 18 hasar + üstüne atılma); gözler ve aura kızıl parlar.
- Hasar: ok `hit_by_projectile` (34), taş `hit_by_stone` (9); yay çekişi `proj_damage_mult` ile ölçeklenir. Ölünce yere devrilir.
- Baş üstünde `BARBAR ❤ can` etiketi (Label3D billboard).
- Öldürünce: `has_crossbow = true` + 6 bolt, `boss_defeated`, 7 rastgele loot, dönüş portalı.

### Kardo — Kartal Boss (`eagle_boss.gd`)
- 140 can; plato arenasında oyuncunun etrafında dairesel uçar (r=9, yükseklik ~7), kanat çırpar, 3.5-6.5 sn'de bir **dalış** yapar (17 hız, 22 hasar, menzil 2.4m).
- **Öfke fazı (%50 can):** yörünge hızı 0.85→1.35, yarıçap 9→7, irtifa 7→5.5, dalış hızı 17→22, dalış hasarı 22→32, dalış aralığı 3.5-6.5→1.6-3.0 sn; recover sonrası %35 ihtimalle beklemeden tekrar dalar; gözler kızıl parlar.
- Hasar: ok (30), taş (10), `proj_damage_mult` ölçekli; dalış hasar alınca "recover" durumuna geçer.
- Baş üstünde `KARDO ❤ can` etiketi (uçarken de takip eder).
- Öldürünce: `eagle_defeated`, +4 bolt, 7 rastgele loot, pembe dönüş portalı → Gül Ana.

### Rastgele Arena Loot'u (`_spawn_arena_rewards`)
- Boss ölümünde 7 adet; boss yenildiyse her arena girişinde 3-4 adet küçük set.
- Ağırlıklı rastgele türler: para (20-90), ok (5-15), bolt (1-3, nadir), et, pişmiş et, kurutulmuş et, meyve, can iksiri (30-60), silah yükseltme kristali (nadir).
- Parlayan emissive küre + OmniLight; `arena_reward` grubu, `reward_kind`/`reward_amount` meta.
- Oyuncu `_pickup_area` ile üzerine yürüyünce `_collect_arena_reward` çalışır; çanta doluysa eşya yerde kalır.

---

## 7. Günlük Görev Havuzu & Diğer Sistemler

- `QUEST_POOL`: Yangın Söndür (3), Et Topla (4), Odun Topla (5), Meyve Topla (5), Pişmiş Et Hazırla (2) — her gün rastgele, bir öncekiyle aynı olmaz; gece yarısı (`_on_new_day`) tamamlanmayan görev başarısız sayılır.
- `report_event(kind)`: `fire`, `meat`, `wood`, `fruit`, `cooked`, `rabbit_kill`, `spider_kill` event'leri; örümcek öldürme `spider_kills` sayacını artırır ve 3'e ulaşınca `boss_unlocked` açar.
- Skor: görev ödülleri + yangın söndürme + basketbol.

---

## 7b. Hikâye Hattı

- **Giriş sinematiği:** Kontrol ipuçları bittikten sonra bir kez oynar (`story.intro1-4`, `story_intro_done` kayıtla saklanır). Kayıtlı oyunda atlanır.
- **Şirin Dayı diyaloğu:** `[E]` → `NpcDialog` ile "Mağara / Arena" ve "Sohbet" seçenekleri. Arena seçeneği duruma göre: görev ver (3 tavşan), geçit açıkken arenaya ışınlar, boss sonrası kapanış repliği. Sohbet turları Gül Ana/elma ve Barbar hakkında çapraz ipuçları içerir (`sirin.chat1-5`). Diyalog yoksa eski notice davranışına düşer (`_npc_send_to_arena_fallback`).
- **Gül Ana sohbeti:** `gul.chat5-6` eklendi — Şirin Dayı'ya yönlendirme ve Kardo/geçit ipucu.
- **Lore notları:** 4 okunabilir parşömen (`scripts/lore_note.gd`): `welcome` (ev yanı), `sirin` (mağara), `gul` (külübe önü), `eagle` (dağ geçidi). `[E]` → diyalog; ilk okunuşta +15 puan, `lore_notes` kayıtla saklanır.
- **Boss sonrası hikâye:** Barbar ölünce "doğuya, Gül Ana'nın külübesine git" bildirimi; Kartal ölünce final duyurusu + 200 bonus puan (`notice.story_after_bear`, `notice.story_final`).
- **Lore zinciri:** 3+ not okununca dağ geçidinde 6 ödüllük gizli hazine belirir (`notice.lore_cache`, `_lore_cache_spawned` kayıtla).
- **Tacir Eren:** diyaloğa "🗺️ Ada hakkında" seçeneği — hikâye ilerlemesine göre 6 bağlamsal ipucu (`merchant.hint_*`).
- **Seren epilogları:** sohbet havuzu 8 satıra çıktı (şarkı mırıldanma dahil); "📜 İstek" butonu 3 aşamalı zincir görev verir — Meyve Topla → Pişmiş Et → Odun (`CHAIN_QUESTS`, `seren_chain_done` kayıtla). `QUEST_POOL`'a "4 Tavşan Avla" eklendi.

---

## 8. Dünya & Atmosfer

- Prosedürel arazi (`FastNoiseLite`), tepe/çukur, su (göl + nehir), yol, ev, mutfak merdiveni.
- Ağaçlar (yuvarlak + karaçam varyantı), çalılar, çimen, çiçekler, su kenarı sazları, göl/nehir nilüferleri, ağaç dibi mantarları (oyuncu gövdesiyle çarpışmaz, etkileşim ray'i katman 2'yi tarar), devrilmiş kütükler, kayalar, bulutlar, yıldızlar, dağ platosu — yeni ögeler MultiMesh + `visibility_range` ile; zemin `_ground_y_low` ile örneklenir (eğimde havada kalma yok).
- Hayvanlar: tavşan (çoğu gece saklanır), kuş (gece saklanır, gündüz cıvıltı), okla/taşla hedef. **Kurt** (5 can, 10 hasar) ve **yaban köpeği** (4 can, 7 hasar) gündüz pasif dolaşır, gece `_predator_ai` ile oyuncuyu kovalayıp ısırır; tek isabette ölmezler.
- **Bekçi köpeği:** Çiftliği devriye gezer ve kurt/yaban köpeği/örümcek gibi tehditlere saldırır. `R` (`dog_call`) ile ıslık çalınır: köpek devriye/kovalamadan çıkıp çiftlik sınırına bakılmadan oyuncuyu takip eder; nehir karşısındaysa köprü rotası izler, uzaksa ışınlanmaz koşarak gelir. `E` ile tekrar kapatılınca normale döner.
- **Örümcek varyantları:** `mine_spider.gd` içinde `normal` (3 can, 2.6 hız), `fast` (2 can, 4.6 hız, küçük), `brute` (8 can, 1.7 hız, 1.45 ölçek, 16 hasar). Madende ve dış dünyada karışık doğarlar; dış dünyada zehir uygulamaz, sadece hasar verir.
- Gün/gece: `time_of_day`, `day_count`, güneş/ay DirectionalLight, sis, mum ışıkları, yağmur (gece rastgele).
- **Gece ambiyansı:** cırcır böceği loop'u Ambiyans bus'ta yalnızca geceleri çalar; ateş böcekleri MultiMesh olarak `sun_height < -0.05` iken görünür.
- **Ses kanalları:** `SFX.ensure_buses()` Master altında `Music` / `SFX` / `Ambient` bus'ları oluşturur (GameSession._ready). Müzik, kuşlar/rüzgar/yağmur/şelale/su/böcek/ateş/cırcır Ambient'te; adım, yemek, silah, kapı, boss sesleri ve tüm `SFX.play_2d` efektleri SFX'te. Ayarlar menüsünde Ses sekmesinde müzik/efekt/ortam sliderları (`vol_music`/`vol_sfx`/`vol_ambient`).
- **Performans:** `_ready` bölümleri `await process_frame` ile frame'lere yayılır; `SFX.warm_async` kuş/müzik/su loop'larını `WorkerThreadPool`'da üretir; `GameSession.preload_game_scenes` şehir/maden sahnelerini threaded yükler; `models.gd` primitive mesh'leri parametre bazlı paylaşır; loading ekranı `GameSession.world_ready` bekler. Export preset'lerinde `exclude_filter` (testler, tools, docs, eklenti editör dosyaları) + `script_export_mode=1` (binary token) aktif.
- **NPC engel kaçınması:** `_npc_steer_dir` opsiyonel `body_radius` ile gövde hacmini küre sorgusuyla test eder (`_npc_body_blocked`, 0.7 m + 1.5 m derinlik); `_npc_point_blocked` hedef/ışınlanma noktalarını eler. Seren (`girl_npc.gd`) ve Tacir (`merchant.gd`) `body_radius` 0.35/0.45 kullanır.
- Basketball, targets (atış poligonu), pişirme tenceresi, şarj pad'i.

---

## 9. HUD

- Can barı, çanta barı + yük göstergesi (`🎒 x/30 [silah]`), dayanıklılık barı.
- **Çanta slotları:** 24 yuva; her eşya tipi `ceil(adet/20)` yuva kaplar (`BAG_SLOTS`/`ITEM_STACK_LIMIT`). Envanterde "Yuva: x/24" göstergesi, eşya tooltip'inde yığın bilgisi, sandık/ticaret transferleri yuva+yük kontrolü yapar. Sıralama seçici: tanım sırası / isim / adet.
- Gün/saat, yangın sayacı, skor, aktif görev (`Görev: ad x/y (+puan)`).
- Etkileşim ipucu `[E]`, pusula (iğne + kuzey harfi), `▼ Dron` ve `▼ Portal` yön okları.
- Dron modunda: pil/su barları, görev etiketi.
- Alt taraf: toast bildirimleri ("Çanta dolu!", "+50", "✨ +3 Ok").

---

## 10. Kayıt / Yükleme (`menu.gd`)

`user://save.cfg` — `settings` (hassasiyet, tam ekran, MSAA, sis, gölge, dil, ses + `vol_music`/`vol_sfx`/`vol_ambient` kanal sesleri) + `state`:

- Oyuncu: pozisyon, et/odun/ok/**bolt**/meyve/elma/pişmiş/kurutulmuş et, can, silah modu, `has_crossbow`, `weapon_upgrades`, `money`, `armor_level`.
- Dron: pozisyon, pil, su.
- Dünya: `day_count`, `time_of_day`, `score`, `spider_kills`, `spider_quest_given`, `spider_quest_done`, `boss_unlocked`, `boss_defeated`, `gul_quest_given`, `eagle_unlocked`, `eagle_defeated`, `spider_quest_day`, `spider_quest_done_day`, yangın durumları, kapı, ışıklar, sandık.
- Boss kalıcılığı: `boss_defeated`/`eagle_defeated` yüklenince bear/eagle `_die(true)` ile yerde kalır, dönüş portalları kurulur, mağara/geçit ışıkları açılır.

---

## 11. Proje Dosya Haritası

### Çekirdek / altyapı

| Dosya | Görev |
|-------|-------|
| `main.tscn` | Ana sahne (Player, HUD, Drone, envanter vb.) |
| `city.tscn` / `mine.tscn` | Şehir ve maden alt sahneleri |
| `world_gen.gd` | Dünya **host**'u: state, HUD, modül örneklemesi, delege wrapper'lar |
| `player.gd` | Oyuncu **host**'u: hareket, kamera, HUD, hasar/zırh, modül örneklemesi, wrapper'lar |
| `game_session.gd` | Oturum köprüsü: `save_player`/`restore_player`, `save_world`/`restore_world`, ses bus kurulumu |
| `menu.gd` | Menü, ayarlar (ses/hassasiyet/FOV/kalite/kontroller), kayıt/yükleme, checkpoint |
| `scripts/game_settings.gd` | Erişilebilirlik/genel ayarlar (FOV, UI ölçeği, renk körü, dokunmatik, kalite) |
| `scripts/input_bindings.gd` | Merkezi tuş bağlama (kullanıcı yeniden bağlayabilir) |
| `scripts/graphics_quality.gd` | Grafik kalitesi ön ayarları (Düşük→Ultra) |
| `scripts/ui_theme.gd` | Kodla kurulan UI'lar için ortak ölçüler |
| `scripts/ui_anim.gd` | UI mikro animasyonları: `pop_in`, `shake`, `slide_in/out`, `fade_out_then`, `decorate_buttons`, `window_root` — menü/panel açılış-kapanış geçişleri |
| `scripts/npc_locomotion.gd` | NPC yumuşak hareket yardımcıları: `ease_speed` (ivme/ivmeli yavaşlama), `turn` (sınırlı dönüş hızı), `velocity` (heading+speed → vektör). Tacir, Seren, mağara NPC'si ve şehir yayaları ani hız/yön değişimi yerine doğal yay çizer |
| `scripts/LanguageManager.gd` | TR/EN çeviri sözlüğü + `t()` |
| `scripts/sfx.gd` | Prosedürel ses sentezi + Music/SFX/Ambient bus yönetimi |
| `scripts/models.gd`, `scripts/model_detail.gd` | Prosedürel model kütüphanesi (hayvan/NPC/ev primitifleri) |
| `scripts/loading_screen.gd` | İlk açılış yükleme ekranı |
| `scripts/map_overlay.gd` | `M` harita katmanı (POI işaretleri) |
| `scripts/touch_controls.gd` | Mobil dokunmatik kontroller |

### Dünya modülleri (`scripts/world/`, host: `world_gen.gd`)

| Dosya | Görev |
|-------|-------|
| `world_builder.gd` | Arazi/su/bitki üretimi, ev, çiftlik, şehir, mağara yapıları, shader'lar |
| `quest_system.gd` | Görev havuzu + zincir, seviye/ödül, tutorial, hikâye girişi, notice'lar |
| `arena_manager.gd` | Boss arenaları, ışınlanma, dönüş portalları, arena loot, Şirin sonuçları |
| `day_night_cycle.gd` | Gün/gece döngüsü, ortam, yağmur/toz, ambient sesler |
| `world/map_look.gd` | Tüm haritaların ortak kamera efektleri (tonemap, renk derecelendirme, bloom, SSAO/SSR, sis aralığı) ve gün ışığı eğrisi (ambient, sis rengi, glow); ana harita `day_night_cycle.gd`, şehir `city_world.gd`, maden `mine_world.gd` tarafından kullanılır. Ortak bulutlar (`spawn_clouds`/`tick_clouds`, sabit tohum) ve saat/gün paneli (`build_watch_panel`) da burada |
| Zaman/hava paylaşımı | Şehir ve ana harita aynı `time_of_day` ölçeğini (gün = 28800 sn) ve aynı yağmur/toz/bulut durumunu kullanır. Durum `GameSession.world_state` üzerinden taşınır (`time_of_day`, `day_count`, `rain_*`). Şehre gidiş ve dönüş 1'er saat ilerletir (toplam 2 saat); dönüşte şehirde geçen gün sayısı `city_day_wraps` ile ana haritaya aktarılır |
| `npc_manager.gd` | NPC spawn + etkileşim (Şirin Dayı, Gül Ana, tüccar, kız, mağara NPC'si) |

### Oyuncu modülleri (`scripts/player/`, host: `player.gd`)

| Dosya | Görev |
|-------|-------|
| `weapon_system.gd` | Silah modları, atış/çekiş, ok/bolt, hasar göstergeleri |
| `player_inventory.gd` | Çanta yük + yuva hesabı, toplama, üretim/pişirme, hotbar, et bozulması |
| `player_interaction.gd` | `[E]` etkileşimleri, nesne tutma, top atma, su içme |

### Dünya nesneleri / NPC'ler

| Dosya | Görev |
|-------|-------|
| `inventory.gd` | Envanter & üretim arayüzü (Tab/I) |
| `drone.gd` | Dron kontrolü, su, pil, şarj |
| `fire.gd` | Kamp ateşi / yangın davranışı |
| `cooking_pot.gd` | Pişirme etkileşimi |
| `animal.gd` | Tavşan/koyun vb., kuş sesleri. `sidewalk_route` dolu olan şehir kedi/köpekleri kaldırım rotasında yürür ve yola çıkmaz (rota üzerindeki sokak kesişimleri hariç) |
| `bug.gd` | Böcekler (ambient ses) |
| `apple.gd`, `meat.gd`, `tree_wood.gd`, `gold_ore.gd`, `waterfall_chest.gd` | Toplanabilir kaynaklar |
| `boss_bear.gd` | Barbar boss AI (+%50 öfke fazı) |
| `eagle_boss.gd` | Kardo boss AI (+%50 öfke fazı) |
| `gul_npc.gd`, `girl_npc.gd`, `girl_ui.gd`, `merchant.gd`, `cave_npc.gd`, `npc_dialog.gd` | NPC'ler ve diyalog pencereleri |
| `trade_ui.gd` | Tacir ticaret arayüzü |
| `storage.gd`, `chest.gd`, `bed.gd`, `door.gd`, `light_switch.gd`, `farm_gate.gd` | Etkileşimli nesneler |
| `phone.gd`, `phone_ui.gd` | Evdeki telefon (E ile açılır); rehberdeki 4 karakterle sohbet. AI kapalıyken (`ai_mode == 2`) hazır sorular önceden yazılmış cevap verir; sohbet geçmişi `save.cfg` içinde `phone_chat` bölümünde kişi bazında tutulur |
| `farm_plot.gd`, `farm_task.gd` | Tarla/büyüme ve çiftlik görev objeleri |
| `city_world.gd`, `city_pedestrian.gd`, `city_vehicle.gd`, `city_shop.gd`, `city_return_npc.gd`, `city_pause_menu.gd` | Şehir alt sahnesi ve içeriği. `city_world.gd` zemini 240×240 (2 katı), `_is_on_road` sokak şeritlerini tanımlar |
| `city_traffic_brain.gd` | Ambiyans araç sürüş kuralları (saf statik yardımcılar): IDM hızlanma, durma çizgisi, sağdan gelene yol verme (sinyal kapalıyken), acil araç önceliği ve sonraki düğüm seçimi (U dönüşü yok). `city_vehicle.gd` bu kuralları kullanır |
| `city_npc.gd` | Şehir yayaları ve kedi/köpekler. `sidewalk_routes()` 7 kaldırım rotasını verir; yayalar ve hayvanlar aynı rotaları kullanır |
| `city_pedestrian.gd` | Yayaların adı, mesleği ve hedef yeri var (hedef, rotadaki bir köşe). Hedefe varınca kısa bekleyip yeni hedef seçer. Yanındaki etiket "İsim · Meslek → Hedef" gösterir. Sohbet kısa selamlaşma ya da meslek/hedef/şehir konuşmasıdır; son konuşma isimleriyle birlikte bir süre kalır. Kaldırımda ve parkta (bankta oturan, bekleyen yayalar dahil) yakın yaya sohbet başlatabilir; araç engeli 6 m, süren sohbet araç yaklaşınca kesilir |
| `mine_world.gd`, `mine_entrance.gd`, `mine_exit.gd`, `mine_spider.gd` | Maden alt sahnesi ve içeriği |
| `lore_note.gd` | Okunabilir hikâye notu (parşömen) |
| `balloon.gd` | Panayır balonu (vurulabilir, ödüllü) |
| `target.gd` | Atış poligonu hedefi |
| `basketball.gd` | Basketbol potası/skor bölgesi |
| `model_showcase.gd`, `test_load.gd` | Geliştirici/test sahneleri |

### Araçlar / testler

| Dosya | Görev |
|-------|-------|
| `tools/split_gd.py`, `tools/cfg_world.py`, `tools/cfg_player.py` | `world_gen.gd`/`player.gd` → modül bölücü (tek seferlik refactor aracı) |
| `tests/run_tests.gd` | Headless test koşucusu: `Godot --headless -s res://tests/run_tests.gd` (GUT'süz; dil anahtarı, save/load round-trip, state anahtarları) |
