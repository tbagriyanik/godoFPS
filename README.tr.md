# godoFPS v2.4

[![Godot](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Sürüm](https://img.shields.io/badge/sürüm-2.4-orange)](https://github.com/tbagriyanik/godoFPS/releases)
[![Platformlar](https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Android%20%7C%20Web-informational)](https://tbagriyanik.github.io/godoFPS/)

> [🇬🇧 English](README.en.md) | 🇹🇷 **Türkçe**

**Godot 4.8** ile geliştirilen birinci şahıs hayatta kalma oyunu. Prosedürel dünyayı keşfedin, görevleri tamamlayın, avlanın ve savaşın, tarım yapın, üretin, ticaret yapın, su püskürten dronu kullanın ve gün/gece döngüsünde hayatta kalın.

**Tarayıcıda oyna:** <https://tbagriyanik.github.io/godoFPS/>

## Oynanış

- Tepeler, nehirler, şelale, yollar, ev, hayvanlar, hava durumu ve gece ambiyansı içeren prosedürel arazi.
- Üç silah: taş, gerilerek kullanılan yay ve nadir bolt kullanan arbalet.
- İki boss arenası: ayı Barbar ve kartal Kardo. İkisi de canları %50'ye inince öfkelenir.
- Gül Ana'nın elma görevi, Seren'in hediyeleri ve Şirin Dayı'nın tekrarlanabilir günlük örümcek görevi.
- Tarım, ürün büyümesi, otomatik yeniden ekim, pişirme, kurutma, et bozulması, sandıklar ve 24 yuvalı çanta.
- Tacir Eren ile ticaret, üç zırh seviyesi ve silah yükseltmeleri.
- Batarya ve su yönetimi gerektiren dron yangın söndürme görevi.
- Checkpoint, ölüm sonrası geri dönüş, kayıt/yükleme, iki dilli arayüz ve bağımsız müzik/efekt/ortam ses ayarları.

## Kontroller

| Girdi | İşlem |
| --- | --- |
| `WASD` | Hareket |
| Fare | Kameraya bakış |
| `Space` | Zıplama |
| `E` | Etkileşim, toplama, açma veya drona binme/inme |
| `1` / `2` / `3` | Taş, yay veya arbalet seçimi |
| Sol fare tuşu | Saldırı; yayda basılı tutunca gerilim |
| Sağ fare tuşu | Menzilli silahlarda nişan; fizik nesnelerini tutup sürükleme |
| `Tab` / `I` | Envanteri açma/kapatma |
| `K` | Ok üretme |
| `V` | Mini haritayı açma/kapatma |
| `Esc` | Açık arayüzü kapatma |

## Kullanım ve oynanış

### Oyuna başlama

1. Yeni oyun için **Başla**, son kaydı yüklemek için **Devam Et** seçeneğini kullanın.
2. **Ayarlar** menüsünden Türkçe veya İngilizceyi seçin; fare hassasiyetini, görüntü seçeneklerini ve müzik, efekt, ortam ses seviyelerini ayrı ayrı ayarlayın.
3. Oynarken HUD'ı takip edin: can, çanta kapasitesi, açlık, susuzluk, pusula, aktif görev ve etkileşim uyarıları ekranda gösterilir.
4. Etkileşim uyarısı çıktığında `E` tuşuna basın. Önce nesneye veya karaktere nişan alın; crosshair ve uyarı hedefi gösterir.

### İlk hayatta kalma döngüsü

Evin çevresinden odun, meyve, et ve taş toplayın. Ağırlık ve 24 yuvalı çanta sınırını kontrol etmek için `Tab` veya `I` ile envanteri açın. Açlıkta yemek yiyin, susuzluğu gidermek için su için veya suya girin; çiğ eti bozulmadan önce kamp ateşinde pişirin. Çanta doluysa yere düşen eşyalar yer açılana kadar dünyada kalır.

`K` ile odundan ok üretin, yedek cephane bulundurun ve ilk çatışmalarda taşı kullanın. Yayla atış yaparken sol fare tuşunu basılı tutun; tam gerilmiş ok daha güçlü ve düz gider. Arbalet ileride açılır ve sınırlı bolt kullanır; bolt'ları zor karşılaşmalar için saklayın.

### Görevler ve ilerleme

Görev almak için yakındaki NPC'lerle `E` tuşuyla konuşun. Gül Ana'nın elma görevi kartal arenasına giden yolu açar. Şirin Dayı'nın günlük örümcek görevi yeterli örümcek yenilince mağara geçidini açar. Görevleri tamamlayıp ödülleri alın; işaretli konumları bulmak için mini haritayı (`V`) ve pusulayı kullanın.

Arena öncesinde yemek, cephane, zırh ve iyileşme planınızı hazırlayın. Boss'lar canları %50'nin altına düşünce daha saldırgan olur. Dönüş portalları arenadan çıkmayı sağlar; checkpoint'ler ve ölüm menüsü başarısız denemelerden sonra geri dönmenize yardımcı olur.

### Dünya aktiviteleri

- **Tarla:** Ekin ekin ve hasat edin; hazır parseller otomatik yeniden ekilir. Uyurken ekinler büyümeye devam eder.
- **Ticaret:** Tacir Eren'i bularak kaynak satın, zırh ve bolt alın, silah yükseltmelerini kullanın.
- **Dron görevi:** `E` ile drone binin, yangınlara uçun ve batarya ile su çubuklarını izleyerek su püskürtün. Şarj podunda dolum yapın.
- **Şehir ve maden:** Yeni karşılaşmalar, kaynaklar ve ilerleme fırsatları için bağlantılı bölgeleri keşfedin.
- **Gün ve gece:** Görüş, hayvan davranışı, hava durumu ve NPC'lerin bulunabilirliğine göre yolculuk ve görev planlayın. Uyku zamanı ilerletir ve canı yeniler.

### Kayıt ve ayarlar

Oynanış ve ayarlar `user://save.cfg` dosyasına kaydedilir. Kayıtta oyuncu konumu, envanter, can, silahlar, zırh, görevler, tarla ilerlemesi, dünya durumu, zehir etkileri, dil ve ses seviyeleri bulunur. Menüdeki kayıt/yükleme akışını kullanın ve kayıt işlemi sürerken oyunu kapatmayın.

## Kaynaktan çalıştırma

### Gereksinimler

- Godot 4.8.
- Forward Plus projesiyle uyumlu masaüstü renderer.
- Tarayıcı build'leri için WebGL 2.0.

Depoyu Godot'a import edip **Play Project** düğmesine basın. Ana sahne `res://main.tscn` olarak ayarlanmıştır. Proje Jolt Physics kullanır ve Dialogue Manager, Godot AI ve Godot Omni entegrasyonlarını içerir.

### Headless testler

```powershell
Godot_v4.8.0-rc3_win64.exe --headless --path . -s res://tests/run_tests.gd
```

Bu testler dil anahtarlarını, kayıt/yükleme round-trip'lerini, ayarların kalıcılığını ve oyuncu durum anahtarlarının tutarlılığını kontrol eder. Tam editör, çalışma zamanı ve manuel regresyon akışı için [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) dosyasına bakın.

## Dışa aktarma

GitHub Actions iş akışı Windows, Linux, macOS, Android ve Web paketlerini oluşturur. Başarılı Web build'leri GitHub Pages'e dağıtılır; release dosyaları [GitHub Releases](https://github.com/tbagriyanik/godoFPS/releases) sayfasında yayınlanır.

### Windows

Windows build'ini çalıştırmak için `godoFPS-windows.exe` ve `godoFPS-windows.pck` aynı klasörde bulunmalıdır:

```powershell
.\Godot_v4.8.0-rc3_win64.exe --headless --path . --export-release "Windows Desktop" build/Windows/Game.exe
```

### Web

Web export'larını `file://` ile doğrudan açmak yerine HTTP üzerinden sunun:

```powershell
cd build\Web
python -m http.server 8000
```

Ardından WebGL 2.0 destekleyen bir tarayıcıda `http://localhost:8000` adresini açın.

## Proje dokümantasyonu

- [English README](README.en.md)
- [Ana proje README'si](README.md)
- [QA ve regresyon kontrol listesi](docs/QA_CHECKLIST.md)
- [Güvenlik politikası](SECURITY.md)

## Lisans

Bu proje açık kaynaklıdır ve eğitim/oyun geliştirme amacı taşır. Uygulanabilir koşullar için depo ve asset lisanslarını kontrol edin.
