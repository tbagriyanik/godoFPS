# yeniFPS

Godot 4.7 ile geliştirilen First Person Survival (FPS) oyunu. Terim, av, yapım, pişirme, yangın söndürme görevi, dron ve gün/gece döngüsü içerir.

## Özellikler

- **Oyuncu hareketi:** WASD hareket, zıplama, yerçekimi, fareyle kamera kontrolü, fare yakalama (captured mouse).
- **Silahlar:** Taş (1) ve Ok (2). Ok üretimi (K tuşu, odun harcar), şarjlı atış gücü.
- **Envanter & Can:** Et, pişmiş et, kurutulmuş et, odun, ok, meyve sayaçları; can çubuğu ve çanta çubuğu HUD'da. Meyve ye, et ye, iyileşme.
- **Envanter Arayüzü:** Tab veya I tuşu; kaynaklar, üretim butonları, yiyecek butonları, oyunu duraklatır.
- **Menü & Ayarlar:** Başla / Devam Et, Ayarlar (hassasiyet, tam ekran, MSAA, sis, gölgeler), Çıkış, Oyunu Sıfırla. Ayarlar `user://save.cfg` kaydedilir.
- **Dünya:** Prosedürel arazi (tepe, su, yol, ev), ağaçlar, kaya, çimen, bulutlar, hayvanlar (tavşan/kuş).
- **Gün / Gece Döngüsü:** `day_count`, `time_of_day`, ışık/ambient değişimi, gün etiketi.
- **Yangın Görevi:** Yangınlar spawn olur, dron su püskürterek söndürülür, tüm yangınlar söndüğünde görev tamamlanır, zamanlayıcıyla yeniden canlanır.
- **Dron:** `[E]` ile bin/çık, hareket, su beam, batarya ve su barları, şarj podunda şarj/su dolumu.
- **Kamp Ateşi / Pişirme:** Et ile iyileşme, kamp ateşi et pişirir.
- **Kaydet / Yükle:** Oyuncu konumu, envanter, can, dron durumu, gün, yangın durumları `user://save.cfg` dosyasında saklanır.
- **HUD:** Can, çanta, yangın sayacı, gün, puan, etkileşim ipucu (`[E]`).

![Ekran](ekran1.png)

## Kontroller

| Tuş | İşlem |
|-----|-------|
| WASD | Hareket |
| Space | Zıpla |
| Fare hareketi | Kamera / bakış |
| Sol tık | Atış / su püştürme (dron içindeyken) |
| E | Etkileşim (nesne / dron / kamp ateşi) |
| 1 | Taş modu |
| 2 | Ok modu |
| K | Ok üret (odun x1 → ok x3) |
| F | Meyve ye |
| Tab / I | Envanter aç/kapat |
| Esc | Menü aç / devam et |

Dron içindeyken: Q / Space yukarı, Z / C / Shift aşağı.

## Gereksinimler

- Godot 4.7.x (4.x serisi)
- Editör eklentileri: `addons/godot_ai` (Godot AI / MCP), `addons/godot_omni` (Godot MCP Omni)
- Python 3.11–3.14 + `uv` (MCP sunucusu için, godot_ai gereksinimi)

## Kurulum & Çalıştırma

1. Depoyu klonlayın / indirin.
2. Godot editörü ile `D:\godot\oyun\yeni\yeniFPS` klasörünü proje olarak açın.
3. **Project > Project Settings > Plugins** sayfasında **Godot AI** ve **Godot MCP Omni** eklentilerini etkinleştirin.
4. Ana sahnede `res://main.tscn` zaten ayarlı (`project.godot`'daki `run/main_scene`).
5. Oyunu başlatmak için editördeki **Play** düğmesini kullanın (veya `project_run(mode="main")` MCP komutu).

## Proje Yapısı

```
yeniFPS/
├── main.tscn              # Ana oyun sahnesi
├── player.gd              # Oyuncu: hareket, atış, envanter, can, etkileşim
├── inventory.gd           # Envanter / üretim / yeme arayüzü (Tab/I)
├── menu.gd                # Ana menü, ayarlar, kayıt/yükle
├── world_gen.gd           # Arazi, yangınlar, gün/gece, görev, hayvanlar, çimen
├── drone.gd               # Dron: hareket, su, batarya, şarj
├── fire.gd                # Yangın: söndürme, sıfırlama, etkileşim
├── animal.gd              # Hayvan davranışı
├── cooking_pot.gd         # Kamp ateşi / pişirme
├── door.gd, light_switch.gd, target.gd, tree_wood.gd, meat.gd, sfx.gd, models.gd
├── models.gd              # Taş vb. model yapıcı yardımcıları
├── addons/
│   ├── godot_ai/          # Godot AI (MCP core) eklentisi
│   └── godot_omni/        # Godot MCP Omni eklentisi
├── docs/
│   └── QA_CHECKLIST.md    # QA / regresyon kontrol listesi
├── project.godot          # Proje ayarları (Godot 4.7, Forward Plus, Jolt)
├── icon.svg               # Proje ikonu
└── README.md
```

## QA / Regresyon

Değişiklikler sonrası test akışı için [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) dosyasına bakın. MCP smoke akışı (editor_state → project_run → logs_read → editor_screenshot → project_manage stop) ve manuel regresyon kontrol listesi burada toplanmıştır.

## Lisans

Bu proje açık kaynaklıdır; eğitim ve oyun geliştirme amaçlı kullanılabilir.
