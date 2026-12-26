# QA / Regresyon Checklist

Godot: `4.8-stable` | Ana sahne: `res://main.tscn` | MCP: `godot_ai`, `godot_omni`

## 1) MCP Smoke Akışı (her değişiklik sonrası)

Godot editor açık ve MCP bağlıyken:

1. **Durum kontrolü**
   - `editor_state` → `readiness=ready`, beklenen sahne açık.
2. **Oyunu başlat**
   - `project_run(mode="main")`
   - Beklenen: `helper_live=true` veya `session_active=true`; `game_status.status=live` (helper varsa).
3. **Log kontrolü**
   - `logs_read(source="game")` → oyun hatası/yığın izi olmamalı.
   - `logs_read(source="editor")` → yeni parse/script hatası olmamalı.
4. **Görsel smoke (gerektiğinde)**
   - `editor_screenshot(source="game")` veya `source="viewport"`.
5. **Durdur**
   - `project_manage(op="stop")`
   - Tekrar `logs_read(source="editor")` ile kapanış hatası yok mu bak.

> Not: Boot-time parse/load hataları game helper log'una düşmeyebilir; `editor_state.game_status.status="break"` veya `logs_read(source="editor")` kontrol et.

## 2) Manuel Regresyon Checklist

### Başlangıç / Menü
- [ ] Oyun `main.tscn` ile açılıyor, menü görünüyor.
- [ ] Başla/Ayarlar/Çıkış butonları çalışıyor.
- [ ] Hassasiyet slider ve tam ekran ayarı uygulanıyor.
- [ ] Fare yakalama/serbest bırakma beklenen şekilde.

### Oyuncu
- [ ] WASD hareket, zıplama, yerçekimi normal.
- [ ] Kamera/look hassasiyeti ayarla uyumlu.
- [ ] Etkileşim raycast'i (`[E] Aç/Kapa`) doğru nesneleri hedefliyor.

### Dünya / Çevre
- [ ] Zemin, su, yol, ev çarpışmaları normal; spawn/ev çevresinde düşme yok.
- [ ] Gün/saat döngüsü ilerliyor; gündüz/gece ışık/ambient değişimi var.
- [ ] Bulutlar hareket ediyor, kuş/su sesleri uygun durumda çalıyor.
- [ ] Pusula ve HUD etiketleri güncelleniyor.

### Yangın / Görev
- [ ] Yangınlar spawn oluyor, HUD sayaç doğru.
- [ ] Dron su püskürtünce yangın sönüyor, sayaç azalıyor.
- [ ] Tüm yangınlar sönünce görev tamamlandı mesajı çıkıyor.
- [ ] Zamanlayıcı ile sönen yangın yeniden canlanıyor.

### Dron
- [ ] `[E]` ile drone gir/çık çalışıyor.
- [ ] Drone hareketi, su beam, batarya/su barları doğru.
- [ ] Şarj podunda şarj/su dolumu çalışıyor.
- [ ] Drone uzaktayken HUD ok/gösterge doğru.

### Hayvan / Etkileşim
- [ ] Tavşan/kuş spawn ve temel davranışları normal.
- [ ] Etkileşimler (odun/et toplama vb.) envanter/HUD'a yansıyor.

### Performans Smoke
- [ ] İlk 1-2 dakikada belirgin FPS drop/stutter yok.
- [ ] Çimen/ağaç görselleri eksik değil (MultiMesh değişikliği sonrası).
- [ ] Uzun oynatmada log'da tekrarlayan hata/warning birikmiyor.

## 3) Bilinen Gözlem / İzlenecekler

### Platform test sonuçları — 2026-12-13

Son manuel testte gözlenen ve düzeltme sonrası yeniden doğrulanması gereken sorunlar:

- [ ] **Web:** UI/oyun simgeleri bozuk veya beklenmeyen şekilde çiziliyor. Web tarayıcısı ve konsol loguyla tekrar kontrol edilmeli.
- [ ] **Android:** Terrain siyah renkte görünüyor. Mobil renderer, materyal/shader ve texture import durumu kontrol edilmeli.
- [ ] **Windows:** Zemin/terrain oluşmuyor; oyuncu ve nesneler aşağı düşüyor. Dünya oluşturma sırası, terrain node'u ve çarpışma oluşturulması kontrol edilmeli.

Export işleminin tamamlanması bu üç sorunun çözüldüğü anlamına gelmez; her hedef platformda oyunun açılıp oynanması ayrıca doğrulanmalıdır.

- [x] Drone export değerleri: `main.tscn` içinde override yok; `fly_speed` ve `vertical_speed` varsayılanları [drone.gd](D:/godot/oyun/yeni/yeniFPS/scripts/drone.gd) içinde tanımlı. Bu madde kod incelemesiyle kapatıldı.
- [ ] Büyük sahnede taş/bulut için instancing gerekirse ayrıca değerlendirilebilir; mevcut öncelik çimen/ağaç görselleri.

## 4) Headless Testler

Oyun açmadan hızlı regresyon (GUT gerekmez):

```
Godot_v4.8-stable_win64.exe --headless --path <proje> -s res://tests/run_tests.gd
```

Kapsam: `LanguageManager` anahtar bütünlüğü (kodda kullanılan her `_tr("...")` anahtarı TR+EN dolu mu), `GameSession` oyuncü/dünya kayıt-geri yükleme round-trip, `GameSettings` ConfigFile round-trip, `PLAYER_STATE_KEYS`'in player'da tanımlı olması. Çıkış kodu 0 = geçti.

## 5) Hata Raporu Formatı

- **Adım:** ne yapıldı
- **Beklenen:** ne olmalıydı
- **Gerçekleşen:** ne oldu
- **Log:** `logs_read(source="game"|"editor")` çıktısı
- **Görsel:** mümkünse screenshot
- **Durum:** sahne, oynatma durumu, tekrar edilebilirlik
