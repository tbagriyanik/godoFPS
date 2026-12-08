# yeniFPS — Detaylı Özellik Dokümantasyonu

Godot 4.7 ile geliştirilen birinci şahıs hayatta kalma (FPS) oyunu. Prosedürel arazi, avlanma, üretim, pişirme, ticaret, günlük görevler, iki boss arenası ve gün/gece döngüsü içerir.

---

## 1. Genel Bakış

- **Motor:** Godot 4.7 (Forward Plus render, Jolt fizik)
- **Ana sahne:** `res://main.tscn`
- **Dil:** Türkçe / İngilizce (`LanguageManager` merkezi çeviri)
- **Kayıt:** `user://save.cfg` (ConfigFile, `settings` + `state` bölümleri)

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
- **Bolt cephanesi:** Arbalet ok değil **bolt** harcar (`bolt_count`, ağırlık 0.3). Kaynaklar: Barbar öldürme +6, Kardo öldürme +4, arena loot (nadir, ağırlık 0.7), tacirden ×5/100💰. Bolt'lar metalik koyu model + mavi kuyruk; saplanınca geri toplanabilir.
- **Silah geçişi:** `1/2/3` tuşları veya mouse tekerleği; arbalet `has_crossbow` olmadan seçilemez.
- **Arbalet zoom:** Sağ tık basılı tutunca FOV 75 → 45'e lerp, fare hassasiyeti yarıya iner.

---

## 4. Ekonomi: Para, Zırh, Ticaret

### Tacir Eren
- Haritada dolaşan `CharacterBody3D` tüccar; **gece gizlenir**, periyodik olarak kaybolup başka yerde belirir (`merchant.gd`).
- Oyuncu `[E]` ile `trade_ui.gd` arayüzünü açar (oyun duraklar).

### Satış (çantadan)
| Eşya | Fiyat |
|------|-------|
| Ok | 2 💰 |
| Bolt | 15 💰 |
| Et | 4 💰 |
| Meyve | 3 💰 |
| Kurutulmuş et | 6 💰 |
| Pişmiş et | 8 💰 |
| Arbalet | 200 💰 |

### Satın alma — Zırhlar
| Seviye | İsim | Fiyat | Hasar azaltma |
|--------|------|-------|----------------|
| 1 | Deri Zırh | 100 💰 | %15 |
| 2 | Demir Zırh | 250 💰 | %30 |
| 3 | Efsanevi Zırh | 500 💰 | %45 |

Zırh `player.take_damage` içinde `armor_level`'a göre hasarı azaltır. Alınan zırh seviyesi düşürülemez (sadece yükseltilir).

### Bolt satın alma
- Tacir'in "Zırhlar" sütununda **Bolt ×5 — 100 💰** satırı; çanta kapasitesi/yuvası yetmezse buton kilitli.

---

## 5. Görevler ve NPC'ler

### Şirin Dayı (günlük tavşan görevi)
- Mağara girişindeki (`world_gen.gd` → `_build_cave_npc`) NPC; oyuncu `cave_npc_area` yarıçapına girince görev verir.
- Görev: **"3 Tavşan Avla"** — `rabbit_kill` event'i, hedef 3, ödül 80 puan.
- **Günlük kalıcılık:** `npc_quest_done_day` tamamlanma gününü tutar; `save.cfg`'ye yazılır. Aynı gün oyunu kapatıp açınca NPC görevi tekrar vermez ("Selam, iyi avlar!"), ertesi gün `day_count` arttığı için görev yenilenir.
- **Arena erişimi:** Toplam 3 tavşan öldürmek (`rabbit_kills >= 3`) `boss_unlocked` açar → mağara geçidi mor ışıkla açılır. Şirin Dayı'ya `[E]` ile de arenaya ışınlanılabilir (sadece `boss_unlocked` iken).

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
- Ağırlıklı rastgele türler: 💰 para (20-90), 🏹 ok (5-15), 🔩 bolt (1-3, nadir), 🍖 et, 🍗 pişmiş et, 🥩 kurutulmuş et, 🍎 meyve, 💧 can iksiri (30-60).
- Parlayan emissive küre + OmniLight; `arena_reward` grubu, `reward_kind`/`reward_amount` meta.
- Oyuncu `_pickup_area` ile üzerine yürüyünce `_collect_arena_reward` çalışır; çanta doluysa eşya yerde kalır.

---

## 7. Günlük Görev Havuzu & Diğer Sistemler

- `QUEST_POOL`: Yangın Söndür (3), Et Topla (4), Odun Topla (5), Meyve Topla (5), Pişmiş Et Hazırla (2) — her gün rastgele, bir öncekiyle aynı olmaz; gece yarısı (`_on_new_day`) tamamlanmayan görev başarısız sayılır.
- `report_event(kind)`: `fire`, `meat`, `wood`, `fruit`, `cooked`, `rabbit_kill` event'leri; tavşan öldürme ayrıca `rabbit_kills` sayacını artırır ve 3'e ulaşınca `boss_unlocked` açar.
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
- Ağaçlar, kayalar, çimen, bulutlar, yıldızlar, dağ platosu.
- Hayvanlar: tavşan, kuş (gece saklanır, gündüz cıvıltı), okla/taşla hedef.
- Gün/gece: `time_of_day`, `day_count`, güneş/ay DirectionalLight, sis, mum ışıkları, yağmur (gece rastgele).
- **Ses kanalları:** `SFX.ensure_buses()` Master altında `Music` / `SFX` / `Ambient` bus'ları oluşturur (GameSession._ready). Müzik, kuşlar/rüzgar/yağmur/şelale/su/böcek/ateş Ambient'te; adım, yemek, silah, kapı, boss sesleri ve tüm `SFX.play_2d` efektleri SFX'te. Ayarlar menüsünde Ses sekmesinde müzik/efekt/ortam sliderları (`vol_music`/`vol_sfx`/`vol_ambient`).
- Basketball, targets (atış poligonu), pişirme tenceresi, şarj pad'i.

---

## 9. HUD

- Can barı, çanta barı + yük göstergesi (`🎒 x/30 [silah]`), dayanıklılık barı.
- **Çanta slotları:** 24 yuva; her eşya tipi `ceil(adet/20)` yuva kaplar (`BAG_SLOTS`/`ITEM_STACK_LIMIT`). Envanterde "Yuva: x/24" göstergesi, eşya tooltip'inde yığın bilgisi, sandık/ticaret transferleri yuva+yük kontrolü yapar. Sıralama seçici: tanım sırası / isim / adet.
- Gün/saat, yangın sayacı, skor, aktif görev (`Görev: ad x/y (+puan)`).
- Etkileşim ipucu `[E]`, pusula (iğne + kuzey harfi), `▼ Dron` ve `▼ Portal` yön okları.
- Dron modunda: pil/su barları, görev etiketi.
- Alt taraf: toast bildirimleri ("Çanta dolu!", "💰 +50", "✨ +3 Ok").

---

## 10. Kayıt / Yükleme (`menu.gd`)

`user://save.cfg` — `settings` (hassasiyet, tam ekran, MSAA, sis, gölge, dil, ses + `vol_music`/`vol_sfx`/`vol_ambient` kanal sesleri) + `state`:

- Oyuncu: pozisyon, et/odun/ok/**bolt**/meyve/elma/pişmiş/kurutulmuş et, can, silah modu, `has_crossbow`, `money`, `armor_level`.
- Dron: pozisyon, pil, su.
- Dünya: `day_count`, `time_of_day`, `score`, `rabbit_kills`, `boss_unlocked`, `boss_defeated`, `gul_quest_given`, `eagle_unlocked`, `eagle_defeated`, `npc_quest_done_day`, yangın durumları, kapı, ışıklar, sandık.
- Boss kalıcılığı: `boss_defeated`/`eagle_defeated` yüklenince bear/eagle `_die(true)` ile yerde kalır, dönüş portalları kurulur, mağara/geçit ışıkları açılır.

---

## 11. Proje Dosya Haritası

| Dosya | Görev |
|-------|-------|
| `main.tscn` | Ana sahne (Player, HUD, Drone, envanter vb.) |
| `world_gen.gd` | Dünya üretimi, görevler, NPC'ler, arenalar, portal, loot, gün/gece |
| `player.gd` | Hareket, kamera, silahlar, envanter, hasar/zırh, etkileşim, pickup |
| `menu.gd` | Menü, ayarlar, kayıt/yükleme |
| `inventory.gd` | Envanter & üretim arayüzü (Tab/I) |
| `drone.gd` | Dron kontrolü, su, pil, şarj |
| `fire.gd` | Yangın davranışı |
| `animal.gd` | Tavşan/kış davranışı, kuş sesleri |
| `apple.gd` | Elma pickup |
| `meat.gd` | Et pickup |
| `boss_bear.gd` | Barbar boss AI |
| `eagle_boss.gd` | Kardo boss AI |
| `gul_npc.gd` | Gül Ana NPC + elma görevi |
| `merchant.gd` | Tacir Eren gezen tüccar |
| `trade_ui.gd` | Ticaret arayüzü |
| `cooking_pot.gd` | Kamp ateşi / pişirme |
| `chest.gd`, `storage.gd`, `bed.gd`, `door.gd`, `light_switch.gd` | Etkileşimli nesneler |
| `sfx.gd`, `models.gd`, `basketball.gd`, `target.gd`, `tree_wood.gd` | Yardımcılar; `SFX` ayrıca Music/SFX/Ambient bus yönetimi |
| `lore_note.gd` | Okunabilir hikâye notu (parşömen) |
| `scripts/LanguageManager.gd` | TR/EN çeviri |
