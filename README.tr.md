# godoFPS v2.4

[![Godot](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Android%20%7C%20Web-informational)](https://tbagriyanik.github.io/godoFPS/)
[![Languages](https://img.shields.io/badge/Languages-TR%20%7C%20EN-blue)](#)
[![Release](https://img.shields.io/badge/Release-v2.4-orange)](#-son-güncellemeler)

> 🇹🇷 **Türkçe** | [🇬🇧 English](README.en.md)

**Godot 4.8** ile geliştirilen First Person Survival (FPS) oyunu. Terim, av, yapım, pişirme, yangın söndürme görevi, dron ve gün/gece döngüsü içerir.

🎬 **[![Watch the gameplay video / Oyun videosunu izle](https://img.youtube.com/vi/yoYfmKZLxdI/maxresdefault.jpg)](https://youtu.be/yoYfmKZLxdI)**
---

## 🇹🇷 Türkçe

## Son Build

- **Durum:** ✅ Başarılı (örnek)
- **Workflow:** Godot 4.8.0-rc3 - Multi Platform Build
- **Platformlar:** Android, Linux, Windows, macOS, Web
- **Tarayıcıda oyna:** 🌐 https://tbagriyanik.github.io/godoFPS/ — Web build'i her `main`/`master` push'unda GitHub Pages'e otomatik deploy edilir
- **Release:** Tüm platform build'leri başarılı olunca workflow otomatik olarak `releases` sayfasına sürüm oluşturur (dosyalar: `godoFPS-windows.exe`, `godoFPS-windows.pck`, `godoFPS-linux.x86_64`, `godoFPS-linux.pck`, `godoFPS-macos.zip`, `godoFPS-android.apk`, `godoFPS-web.zip`).

### Platform Test Notları (2026-12-13)

Son manuel çalıştırmalarda, dışa aktarma başarılı olsa bile platformlarda aşağıdaki çalışma zamanı sorunları gözlendi:

| Platform | Gözlem | Durum |
|---|---|---|
| Web | Simgeler bozuk görünüyor veya doğru çizilmiyor. | Açık |
| Android | Terrain siyah renkte görünüyor. | Açık |
| Windows | Zemin/terrain yok; nesneler dünyanın altına düşüyor. | Açık |

Bu bulgular [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) dosyasına da işlendi. İlgili düzeltmeler doğrulanana kadar başarılı export/build sonucu tüm platformlarda çalışma testi başarılı anlamına gelmez.

### Son Güncellemeler
- 🏷️ **v2.4:** Oyun sürümü 2.4'e yükseltildi; ayrıntılı kaplumbağa modeli, bağımsız zehir kayıtları ve gelişmiş su etkileşimleri eklendi.
- 🐢 **Hayvan Modeli:** Ayrıntılı kaplumbağa modeli (kabuk plakaları, kafa, ayaklar ve kuyruk) eklendi; model üretici yönlendirmesi güncellendi.
- ☠️ **Zehirlenme Kaydı:** Mayın ve mantar zehirleri bağımsız durumlara ayrıldı; aktif zehir türü ve kalan süre artık `save.cfg`'ye kaydedilip yükleniyor.
- 💧 **Su Fiziği & Dalgalar:** Kutu/top su üzerinde yüzüyor; taş ve ok suya değdiğinde dalga efekti oluşturuyor.
- 🏷️ **v2.3:** Mantar zehirlenmesi, tarla durumunun kayda yazılması, hayvan dinlenme davranışı, yeni ses efektleri, SVG eşya ikonları ve dil/diyalog düzeltmeleri; sürüm numarası 2.3'e yükseltildi (ana menüdeki sürüm etiketi ve uygulama sürümü dahil).
- 🍄 **Mantar Zehirlenmesi:** Doğadaki vahşi mantarlar etkileşimle toplanınca oyuncuya 60 saniyelik zehirlenme uygular (uyarı bildirimi + zehir ekran efekti); Gül Ana ve Şirin Dayı diyalogları bu konuya göre güncellendi.
- 🌾 **Tarla Kayıt Durumu:** Parsel ekim/büyüme/hasat durumu artık `save.cfg`'ye yazılıyor; oyun yeniden yüklendiğinde tarlalar son durumlarına döner, hayvanların ekin yemesi de kayda yansır.
- 💤 **Hayvan Dinlenmesi:** Çimen üzerinde gezen hayvanlar ara ara uzanıp kısa süre dinlenir; gece hız çarpanı ve su kenarında durma davranışları iyileştirildi.
- 🔊 **Yeni Ses Efektleri:** Su dökme, süt sağma, yem verme ve arayüz tıklama sesleri eklendi; tarla görevinde ses çalıyor, su ve rüzgar shader'ları iyileştirildi, düşürülen eşyalar suda yüzen/dalga etkili hale geldi.
- 🎨 **SVG Eşya İkonları:** Envanter, sandık, ticaret ve pişirme arayüzlerindeki emoji ikonların yerine özel SVG doku ikonları kullanılıyor; görev bildirimleri emoji yerine metin içeriğine göre renkleniyor.
- 🛏️ **Uyku & Bildirimler:** Yatak uyuması `can_sleep` kontrolüne bağlandı (uygunsuz durumda uyarı gösterilir); bildirim kutusu ekranın sağ alt köşesine taşındı.
- 🏷️ **v2.1:** Su dalgası ve köpek iyileştirmeleri ile şehir düzenlemeleri (trafik, yayalar ve araçlar); sürüm numarası 2.1'e yükseltildi (ana menüdeki sürüm etiketi ve uygulama sürümü dahil).
- 🏷️ **v2.0:** Tavşan görevi durumu (`rabbit_quest_given`, `rabbit_quest_done`, `rabbit_count`) artık kayıt/yüklemeye kalıcı; görevin ve mağara açılım akışının yeniden açılışta tutarlı kalması sağlandı.
- 🐾 **Hayvan Modelleri & Çiftlik Köpeği:** Yılanın gövde pulları ve kaplumbağanın kabuk plakaları detaylandırıldı; köpek modeline yaka ve sırt işareti eklendi. Çiftlik köpeği takip modunda da çiftlik çevresindeki sınırı aşmadan sahibini takip eder.
- **Silah Modelleri:** Yayın recurve kolları ve deri tutuşu, arbaletin ray/tetik/nişangâh/bolt ayrıntıları ve kazmanın ahşap sapı ile metal başlığı iyileştirildi.
- ⚡ **Yükleme & Build Optimizasyonu:** Tüm export preset'lerinde `exclude_filter` ile testler, araçlar, dokümanlar ve eklenti editör dosyaları paketten çıkarıldı; GDScript'ler binary token olarak paketleniyor. Kuş/müzik/su loop'ları `WorkerThreadPool`'da arka planda üretiliyor; şehir ve maden sahneleri threaded preload ile önceden yükleniyor; `models.gd` primitive mesh'leri paylaşıyor; dünya kurulumu frame'lere yayıldı ve yükleme ekranı gerçek `world_ready` sinyalini bekliyor.
- 🌿 **Doğa Paketi:** Çalılar, karaçamlar (kozalak katmanları + gövde + çarpışma), su kenarı sazları, nilüfer yaprakları ve çiçekleri, ağaç diplerinde mantarlar, devrilmiş kütükler ve yalnızca geceleri görünen ateş böcekleri eklendi — hepsi MultiMesh + visibility range ile. Zemin oturtma `_ground_y_low` ile iyileştirildi; eğimli arazide çimen/çiçek/taş/ağaç havada kalmıyor.
- 🦗 **Gece Ambiyansı:** Geceleri cırcır böceği loop'u Ambiyans kanalında çalar (gündüz kapalı); ateş böcekleri de yalnızca geceleri parlar.
- 📦 **Envanterden Eşya Bırakma:** Eşya hücresindeki `⇩` butonu — tık 1 adet, 0.45 sn basılı tutuş tümünü yere düşürür.
- 💧 **Su Etkileşimi:** Sudan susuzluk otomatik dolar; sudayken ayaklar ıslak sayılır ve sudan çıkınca ~30 sn iz bırakır.
- **Ateş Yeniden Doğuşu:** Söndürülen yangınlar tarla/çiftlik/ev içi/su/yol bölgeleri dışında güvenli noktalara yeniden kurulur.
- 🐇 **Gece Hayvanları:** Çoğu tavşan gece saklanır; yalnızca birkaçı sakin dolaşır, kuşlar da daha az sayıda gecele kalır.
- 🗒️ **Düzeltmeler:** Görev notlarındaki yazı tabla yüzeyine yapışık ve okunabilir; kayıtlı `fog=false` ayarı artık dünya kurulumu tarafından ezilmiyor.
- 🏷️ **v1.7:** Büyük modüler refactor — `player.gd` üç modüle bölündü (`player/player_interaction.gd`, `player/player_inventory.gd`, `player/weapon_system.gd`); dünya sistemleri ayrı script'lere çıkarıldı (`world/world_builder.gd`, `world/arena_manager.gd`, `world/day_night_cycle.gd`, `world/npc_manager.gd`, `world/quest_system.gd`); bark/foliage/rock/wood/water shader'ları iyileştirildi (rüzgar animasyonu dahil); `lore_note.gd` eklendi; web build adımları düzeltildi; genel optimizasyonlar.
- 🐻🦅 **Boss Öfke Fazı:** Barbar ve Kardo canı %50'ye düştüğünde öfkelenir — Barbar hız/pattern olarak güçlenir ve menzil dışından "patis" saldırısı yapar; Kardo daha hızlı döner, daha sık ve sert dalar, recover sonrası bazen beklemeden tekrar dalar. İkisinde de gözler kızıl parlar.
- **Yay Gerilimi & Bolt Cephanesi:** Yay sol tık basılı tutunca gerilir — kiriş oyuncuya çekilir, çubuk dolar; tam çekiş güçlü ve düz atış, yarım çekiş zayıf ve yüksek eğri. Arbalet artık ok değil nadir **bolt** harcar (metallic model); bolt'lar Barbar/Kardo ganimeti, arena loot'u ve Tacir'den (×5/100) temin edilir.
- 🎒 **Slotlu Çanta:** 24 yuva; her eşya tipi yığın başına 20 adet olacak şekilde yuva kaplar. Envanterde "Yuva: x/24" göstergesi, eşya tooltip'inde yığın bilgisi, tanım/isim/adet sıralama seçici; sandık ve ticaret transferleri yuva kontrolü yapar.
- 🔊 **Ses Kanalları:** Master altında ayrı **Müzik / Efektler / Ortam** bus'ları; Ayarlar'da müzik, efekt ve ortam sesleri için ayrı sliderlar. Kuş/rüzgar/yağmur/şelale/su/böcek/ateş Ortam kanalında.
- 🏷️ **v1.6:** Web dışa aktarımı eklendi (GitHub Actions + sürüm `godoFPS-web.zip`), mağara silah tuşları düzeltildi, kazma modeli dikey ve sivri uçlu yapıldı, örümcek zehir efekti (yeşil ekran, 60 sn sayacı), sis hafifletildi, ilk açılışta düşük grafik kalitesi varsayılan.
- **Tarım & Sandık:** Tab menüsünde patates (`🥔`), mısır (`🌽`) ve yemek (`🍲`) simgeleri eklendi; tüm eşyalar sandıklara (chest) koyulup geri alınabilir. Tarla parselleri zıplamadan girilebilecek şekilde zemine yaklaştırıldı. Hazır parsel hasat edildiğinde tohum aynı etkileşimde otomatik tekrar eklenir — ikinci `E` basımına gerek yok.
- 🎒 **Çanta & Toplama:** Çanta doluyken yerdeki eşyalar (et, elma, ok vb.) alınamaz ve yerde kalır.
- 💧 **Hayatta Kalma Uyarıları:** Açlık, susuzluk veya su altında can kaybı yaşandığında ekranda nedenini ve çözümünü gösteren uyarı çıkar.
- ⚙️ **Ayarlar & HUD:** Ayarlar sekmelerine kenar boşluğu (margin) eklendi, gelişmiş ayarlar varsayılan olarak açık gelir. Pusula üzerindeki gereksiz metin kaldırıldı.
- ⛏️ **Mağara Düzeltmeleri:** Mağara içinde 1/2/3 silah tuşları artık çalışıyor ve HUD görünür; kazma modeli dikey ve sivri uçlu yapıldı; örümcek ısırığı kırmızı can hasarı ve zehir uygular (yeşil ekran efekti, 60 saniyelik sayaç, süre dolunca ölüm; ana haritaya dönünce zehir temizlenir).
- 🌫️ **Sis:** Ana harita, şehir ve ayarlardaki sis daha hafifletildi ve daha ileriden başlatıldı, görünümü koyulaştırmamak için.
- ⚙️ **İlk Açılış:** Oyun ilk açılışında grafik kalitesi varsayılan olarak Düşük olarak başlar; sonraki açılışlarda kayıtlı ayar korunur.
- 🏷️ **v1.8:** Sağ tuşla nesne taşıma (_update_grab çağrısı eklendi, hold-to-hold), yaralanma etkisi (kırmızı vignette + kamera sallanması), su altında can barı her kare güncelleniyor, K tuşuyla ok üretimi (craft_arrows), GitHub Actions Godot 4.8.0-rc3'ye yükseltildi, elma ağırlığı 0.4 olarak tutarlı hale getirildi, Seren günlük sağlık/yemek hediyesi kayıt/yüklemeye eklendi, detay.md sürümü 4.8'e güncellendi.
- 🏷️ **v1.9:** Gökyüzü ve gün/gece döngüsü iyileştirmesi (SkySystem), yüzeye özel ayak sesleri (çim, taş, ahşap, metal, kar, beton), Terrain3D entegrasyonu (GDExtension arazi sistemi), tüm haritalarda dinamik gökyüzü (main, city, mine, model_showcase).

### Kod İstatistikleri

- **Toplam GDScript:** `addons/` klasörü hariç 101 `.gd` dosyasında **27.114 satır**.
- Sayım tarihi: **14 Aralık 2026**. Boş satırlar da toplam sayıya dahildir.

### Özellikler

- 🏃 **Oyuncu hareketi:** WASD hareket, zıplama, yerçekimi, fareyle kamera kontrolü, fare yakalama (captured mouse).
- 🔫 **Silahlar:** Taş (1), Ok (2) ve Arbalet (3). Ok üretimi (K tuşu veya envanter butonu, odun harcar). Yayda sol tık basılı tutma = gerilim: kiriş geri çekilir ve doluluk çubuğu dolar; tam çekiş en güçlü/düz atış, yarım çekiş zayıf ve yüksek eğri. Ok ucunu 180° çevrildi, konik siyah kuyruk eklendi, saplanan yerden geri toplanabilir (0.2 saniye bekleme). Arbalet Barbar düşman ödülüdür, nadir **bolt** cephanesi harcar (ok değil); sağ tık ile nişangâh zoom (FOV 45), daha düz uçuş, Tacir Eren'e satılabilir (200 para).
- **Tacir Eren (Tüccar):** Haritada dolaşan gezgin tüccar; gece gizlenir, ara sıra başka yerde belirir. `[E]` ile açılan arayüzden eşyalar (ok, bolt, et, meyve, kurutulmuş/pişmiş et) para karşılığı satılır, para ile 3 seviyeli zırh alınır (%15 / %30 / %45 hasar azaltma), arbalet satılabilir ve **bolt ×5 / 100** satın alınabilir.
- 🛡️ **Para & Zırh:** `money`, `armor_level` ve `armor_durability` sistemi; zırh seviyesi `take_damage`'da hasarı azaltır, dayanıklılık hasar aldıkça azalır. Kırılan zırh (dayanıklılık 0) aynı seviyeden onarım olarak tekrar alınabilir; dayanıklılık kayıt dosyasına yazılır.
- 🎒 **Envanter & Can:** Et, pişmiş et, kurutulmuş et, odun, ok, bolt, meyve, elma, patates, mısır, yemek sayaçları; **24 yuvalı** çanta (yığın başına 20 adet/eşya) + ağırlık kapasitesi — ikisi de doluluk kontrolü yapar. Can çubuğu ve çanta çubuğu HUD'da. Meyve ye, et ye, iyileşme — yiyecek can dolu olduğunda da yiyilebilir, açlığı doldurur. Çanta doluysa "Çanta dolu!" toast uyarısı.
- 📦 **Envanter Arayüzü:** Tab veya I tuşu ile açılır/kapanır (ESC de kapatır); "Yuva: x/24" göstergesi, eşya tooltip'inde yığın bilgisi, sıralama seçici (tanım sırası / isim / adet), kaynaklar (emoji simgeli), üretim butonları, yiyecek butonları, görev günlüğü (Yapılacaklar / Yapılanlar / Tümü filtreli checklist) ve ❌ Kapat butonu; oyunu duraklatır. Çift tık ile eşya sandığa taşınır; 4-9 hızlı kullanım tuşu ataması korunur, boş atanmış slotlar karartılmış görünür.
- ⚙️ **Menü & Ayarlar:** Başla / Devam Et, Ayarlar (hassasiyet, tam ekran, MSAA, sis, gölgeler, **ses: genel + müzik/efekt/ortam kanalları**, dil TR/EN), Çıkış, Oyunu Sıfırla. Tüm menülere ❌ Kapat butonu eklendi. Ayarlar `user://save.cfg` kaydedilir.
- 🌍 **Dünya:** Prosedürel arazi (tepe, su, yol, ev), ağaçlar ve karaçamlar, çalılar, kaya, çimen, çiçekler, sazlar, nilüferler, mantarlar, kütükler, bulutlar, hayvanlar (tavşan/kuş), böcekler (kelebek/arı), deniz yosunları ve gece ateş böcekleri. Tavşanlar su içine girmez; 30 cm'den derine suya giren hayvan ölür. Gece bazen yağmur yağabilir (yerde su damla efekti).
- 💧 **Su & Şelale:** Göl ve nehir (köprü dahil) mevcut; nehrin kuzey kaynağı dağdan şelale olarak dökülür — akan su perdesi, kaynak akıntısı, köpük ve sıçrama parçacıklarıyla. Su içinde yosunlar bulunur, çiçekler yalnızca karada çıkar.
- ⛰️ **Dağlar:** Harita kenarlarındaki dağlık bölgeler yeşil → kaya grisi → zirvede kar beyazı renklenir.
- 🌙 **Gün / Gece Döngüsü:** `day_count`, `time_of_day`, ışık/ambient değişimi, gün etiketi. Gün döngüsü 8 saate çıkarıldı. Gece mavi ay ışığı.
- **Yangın Görevi:** Yangınlar spawn olur, dron su püskürterek söndürülür, tüm yangınlar söndüğünde görev tamamlanır, zamanlayıcıyla yeniden canlanır.
- 🚁 **Dron:** `[E]` ile bin/çık, hareket, su beam (kendine sıkmaması için engellenmiş), batarya ve su barları, şarj podunda şarj/su dolumu. Kamera açısı iyileştirildi, çapraz işaret (crosshair) eklendi.
- **Kamp Ateşi / Pişirme:** Et ile iyileşme, kamp ateşi et pişirir. Pişirme sesi eklendi.
- 🔊 **Ses Sistemi:** `Music` / `SFX` / `Ambient` bus ayrımı — müzik, efekt ve ortam (kuş, rüzgar, yağmur, şelale, su, böcek, ateş) sesleri ayrı kanallardan çalınır ve Ayarlar'da ayrı ayarlanır. Yeme sesi, pişirme sesi (cızırtı + ding), kuş sesleri (kuşa yakınken), böcek vızıltısı (3B, yaklaştıkça duyulur), rüzgar ambient, su splash, şelale sesi, daha fazla ayak sesi varyasyonu, toz efekti (taş yere çarptığında). Nesne alma (pop), atış (whoosh), al/sat (para), üretim (çekiç) sesleri eklendi.
- 🌉 **Köprü:** Eve yakın nehir üzerinde ahşap köprü (plank döşeme, korkuluk, ayaklar); iki ucu da arazinin gerçek yüksekliğine göre ölçülüp hafifçe gömülen eğimli rampalarla başlar — ilk adımda takılma olmaz.
- 🗺️ **Arazi & Su:** Arazi genel olarak yükseltildi ve su yatakları (nehir/göl) dışında karada su birikintisi oluşması engellendi.
- 👹 **Düşman Geçişleri:** Tüm arena ışınlanmaları (mağara, Şirin Dayı, Gül Ana portalı, dönüş portalları) siyah fade geçişi yapar. Kamera düşman arenasına ~55m yaklaştığında HUD kalabalığı gizlenir; sade arayüzde sadece can, çanta ve etkileşim kalır.
- 💾 **Checkpoint & Ölüm Menüsü:** Düşman arenasına girmeden önce ana haritada checkpoint alınır (`user://checkpoint.cfg`); ana haritadayken de ~10 sn'de bir "son sağlam durum" checkpoint'i güncellenir. Ölünce menüde **Son Checkpoint'e Dön** ve **Son Kayıttan Devam** seçenekleri çıkar — ateş, su, düşme dahil her ölümde çalışır.
- 👵 **Gül Ana & Elma Görevi:** Haritanın köşesindeki külübede Nine Gül Ana; `[E]` ile konuşulur, 3 elma ister. Elmalar haritaya ve külübe çevresine serpilmiştir, `[E]` ile toplanır (çanta ağırlığı 0.4). 3 elma teslim edilince +50 can kazanılır, Gül Ana'nın yanındaki **mor taş portal** açılır ve kartal arenasına ışınlar. Kartal yenildikten sonra Gül Ana elma istemek yerine selamlaşır. **Sıra kesin:** elma görevi → portal → kartal yenilgisi → Seren'in belirip etkileşime açılması.
- 👧 **Seren (Küçük Kız):** Kartal yenince Gül Ana'nın külübesi içinde belirir; `[E]` ile diyalog açılır (Sohbet butonuyla çok turlu sohbet). Günde 1 kez **+10 canlık sağlık hediyesi** verir; oyuncu ona meyve/et hediye edebilir (her hediye +10 puan). Diyalog TR/EN desteklidir.
- 😠 **NPC Öfke Tepkisi:** NPC'lere (Tacir, Gül Ana, Seren, Şirin Dayı) ok veya taş isabet ederse kırmızı `!` uyarısı çıkar ve ~20 sn boyunca etkileşim açılmaz; süre bitince normale döner.
- 🏆 **Tek Seferlik Düşman Görevleri:** Ayı'yı Yen, Kartal'ı Yen görevleri tamamlandıktan sonra tekrar yapılamaz/tekrar ödül vermez; Şirin Dayı'nın günlük tavşan görevi günlük tekrar özelliğini korur.
- 🌐 **Tam TR/EN Desteği:** Tüm menüler, HUD, görev listesi, NPC diyalogları, bildirimler, eşya isimleri ve hata/uyarı metinleri iki dilde; Ayarlar'dan anında değişir.
- 🖱️ **Sağ Tıkla Nesne Tutma:** RigidBody3D nesneleri (kutu, dron vb.) sağ tıkla tutulabilir ve sürüklenebilir.
- 🚪 **Kapı:** Açılış yönü tersine çevrildi, metal kulp eklendi.
- 💡 **Lamba:** `[E]` ile aç/kapa (light_energy).
- 📦 **Sandık:** Eşya depolama, kapağı açılma/kapanma animasyonu.
- 🛏️ **Uyku:** Yatakla uyuma sonrası sağlık 100 olur; uyku süresi 4-8 saat arasında rastgele ilerler (tarla büyümesi de aynı süreye göre işler).
- **Et Bozulması:** Çiğ et 24 oyun saati içinde pişirilmez/yemez/satılmazsa bozulur ve envanterden düşer; her parça kendi toplandığı zamana göre ayrı sayılır, "N et bozuldu!" bildirimi çıkar. Pişmiş/kurutulmuş et bozulmaz.
- 🐕 **Çiftlik Köpeği:** Çiftlik ve tarlaların **çevresinde** devriye gezen koruyucu köpek — çitli alana ve tarla toprağına girmez. 7 m içindeki tavşanları kovalayıp ekin aramalarını engeller, 15 m içindeki tavşanı görünce havlayarak kaçırır. Taş, ok ve dron hasarına karşı dokunulmaz, oyuncu 4 m yaklaşınca durup yüzünü döner ve kuyruğunu sallar.
- 🧭 **NPC Yol Bulma:** Yürüyen NPC'ler (Tacir Eren, Seren) duvar, ağaç gövdesi ve engellere çarpıp takılmaz; ilerleme yönünde gövde hacmiyle küre sorgusu yapıp engel varsa çevresinden dolaşır. Hedef/ışınlanma noktaları engel (duvar, ağaç içi vb.) içindeyse elenir.
- 🏙️ **Şehir Dünyası:** Ana haritadan ayrı şehir sahnesi; ızgara sokak ağı, evler, dükkân, parklar, sokak lambaları, seyyar balon standı, kedi/köpek/martı evcil hayvanları, tanımlı güzergâhlarda yürüyen yayalar ve **gerçekçi akan trafik** — arabalar/otobüs sağ şerit kuralıyla sokak çevresinde tur atar, köşelerde yavaşlar, yayalara ve diğer araçlara fren çarpar, bazı araçlar kenarlarda park halindedir. Yayalar farklı hızlarda yürür, güzergâh noktalarında kısa durur ve birbirlerine çarpmamak için kaçınır. Dönüşte 10 altın yol ücreti alınır.
- 🎨 **Standart Arayüz Ölçüleri:** Tüm kodla kurulan pencereler (envanter, sandık, ticaret, diyalog, Seren, şehir menüsü) `UITheme` üzerinden aynı padding/boşluk değerlerini kullanır.
- 🐇 **Şirin Dayı & Günlük Görev:** Mağara girişindeki NPC'ye yaklaşınca günlük "3 örümcek öldür" görevi verir (80 puan). Görevin tamamlandığı gün `save.cfg`'ye yazılır; aynı gün oyunu tekrar açınca görev yeniden istenmez, ertesi gün otomatik sıfırlanır. Toplam 3 örümcek öldürmek mağara geçidini açar (`boss_unlocked`). Görevler bitince Şirin Dayı'ya `[E]` ile arenaya ışınlanılır.
- 🐻 **Düşman Arenası – Barbar (Ayı):** Mağara geçidinden girilen arena; Barbar ayı oyuncuyla dövüşür (ok/taş hasarı, kafa üstünde isim + can etiketi). **Can %50'de öfke fazı:** hız ve hasar artar, cooldown kısalır, menzil dışından "patis" saldırısı eklenir, gözler kızıl parlar. Yenilince ARBALET + 6 bolt kazanılır ve arenaya rastgele parlayan ödül eşyaları (para, ok, nadir bolt, et, meyve, can iksiri, **silah yükseltmesi**) saçılır — üzerine yürüyünce toplanır, çanta doluysa yerde kalır. Dönüş portalı arenaya giriş anında hazırdır; oyuncu istediği an ana haritaya dönebilir, portal arena içinde ekranda ok işaretiyle (`▼ Portal`) gösterilir. Görev tek seferliktir: düşman yenildikten sonra Şirin Dayı arenaya tekrar ışınlamaz.
- 🦅 **Düşman Arenası – Kardo (Kartal):** Dağ platosu arenası; Kardo oyuncunun etrafında dairesel uçar, kanat çırpar, ara sıra üzerine dalar. Kartal sadece kendi arenasında savaşır — oyuncu arena dışındayken doğduğu yerde süzülür, ana haritada oyuncuyu kovalayıp saldırmaz. **Can %50'de öfke fazı:** daha hızlı ve alçak daire çizer, dalışlar sıklaşır ve sertleşir, recover sonrası bazen beklemeden tekrar dalar, gözler kızıl parlar. Yenilince dağdaki kız kurtarılır, +4 bolt ganimeti ve pembe dönüş portalı Gül Ana'nın külübesine döner. Görev tek seferliktir; sonraki girişlerde arena "temizlendi" bildirimi gösterir.
- 💾 **Kaydet / Yükle:** Oyuncu konumu, envanter (elma, **bolt** dahil), can, para, zırh, arbalet, **silah yükseltme seviyeleri**, dron durumu, gün, yangın durumları, tavşan/düşman/kartal bayrakları, Şirin Dayı görev günü, tarla ekim/büyüme/hasat durumları, dil ve kanal ses ayarları `user://save.cfg` dosyasında saklanır.
- 🗺️ **Köşe Minimap:** `V` tuşu ile sol altta, pusulanın üzerinde sürekli görünen küçük radar açılır/kapanır. Oyuncu noktası ortada ilerleme yönünü gösterir; çiftlik, Gül Ana, tüccar, portal ve canlı boss'lar (kırmızı) POI işaretleriyle işaretlenir. Kuzey işareti (`K`) üstte yer alır.
- 🎵 **Dinamik Müzik:** Gündüz (melodik), gece (düşük/ambiyans) ve boss arenasında (agresif/perkalı) farklı müzik döngüleri çalar. Oyuncu boss arenasına girdiğinde veya geceye düştüğünde müzik yumuşak geçişle otomatik değişir.
- 📋 **Tamamlanan Görevler Logu:** Envanter (Tab/I) → **Seviye** sekmesinin altında "Tamamlanan Görevler" başlığı altında geçmişte tamamlanan tüm görevler ve hangi günde tamamlandıkları listelenir. Kayıt dosyasına yazılır, oyun yeniden başlatıldığında korunur.
- 🐺 **Düşman Varyantları:** Ormanda gri **kurtlar** (5 can, 10 hasar) ve **yaban köpekleri** (4 can, 7 hasar) dolaşır; gündüz pasif gezinir, gece oyuncuyu kovalayıp ısırır. Maden örümcekleri artık **normal / hızlı / iri** varyantlarında doğar — hızlılar daha çevik ve düşük canlı, iriler yavaş ama 8 canlı ve 16 hasarlıdır; dış dünyada da karışık örümcek grupları bulunur.
- 💥 **Vuruş Geri Bildirimi:** Etli bir düşmana ok/taş/kazma isabet ettiğinde kısa **hit-stop** (0.055 sn), kırmızı **kan parçacıkları** ve **kamera sarsıntısı** tetiklenir. Sarsıntı yoğunluğu Ayarlar'daki kamera sarsıntısı seçeneğine uyar; art arda isabetlerde 90 ms koruma ile üst üste yığılmaz.
- 🔧 **Silah Yükseltmeleri:** Tacir Eren'de taş, ok ve arbalet için 5'er seviye yükseltme satılır (80/150/280/450/700 💰). Her seviye hasarı **%12** artırır (maks. +%60); arbalet yükseltmesi yalnızca arbalet açıldıktan sonra alınabilir. Arena ganimetinden nadir **yükseltme kristali** de çıkar. Seviyeler kayıt dosyasına yazılır.
- 📥 **Yükleme Ekranı:** İlk açılışta frame'lere yayılan gerçek dünya kurulumu + threaded sahne ön-yükleme ile ilerleme çubuğu gösteren yükleme ekranı çıkar; bar dolduktan sonra dünyanın tamamen hazır olmasını bekler, ardından ana menü açılır. Sonraki açılışlarda doğrudan ana menüye geçilir.
- 📊 **HUD:** Can, çanta, yangın sayacı, gün, saat, puan, görev (üst sol, 2. satır), etkileşim ipucu (`[E]`), pusula, dron ve portal yön okları (`▼`).

![Ekran Başlığı](ekranSplash.png)

### Kontroller

| Tuş | İşlem |
|-----|-------|
| WASD | Hareket |
| Space | Zıpla |
| Fare hareketi | Kamera / bakış |
| Sol tık | Atış / su püskürtme (dron içindeyken) / top fırlatma |
| Sağ tık | Nesne tut / sürükle (grab) / bırak |
| E | Etkileşim (nesne / dron / kamp ateşi / lamba / sandık / NPC) |
| 1 | Taş modu |
| 2 | Ok modu (yay elinde görünür; sol tık basılı = gerilim) |
| 3 | Arbalet modu (sağ tık: zoom; arbalet ödül gerektirir) |
| — | Ok üretimi envanterde (Tab/I → Üretim) |
| — | Meyve yeme envanterde (Tab/I → Yemek) |
| Tab / I | Envanter aç/kapat |
| V | Köşe minimap aç/kapat |
| Esc | Menü aç / devam et |

Dron içindeyken: Q / Space yukarı, Z / C / Shift aşağı.

### Gereksinimler

- Godot 4.8.x (4.x serisi)
- Editör eklentileri: `addons/godot_ai` (Godot AI / MCP), `addons/godot_omni` (Godot MCP Omni)
- Python 3.11–3.14 + `uv` (MCP sunucusu için, godot_ai gereksinimi)

### Kurulum & Çalıştırma

1. Depoyu klonlayın / indirin.
2. Godot editörü ile `D:\godot\oyun\yeni\yeniFPS` klasörünü proje olarak açın.
3. **Project > Project Settings > Plugins** sayfasında **Godot AI** ve **Godot MCP Omni** eklentilerini etkinleştirin.
4. Ana sahnede `res://main.tscn` zaten ayarlı (`project.godot`'daki `run/main_scene`).
5. Oyunu başlatmak için editördeki **Play** düğmesini kullanın (veya `project_run(mode="main")` MCP komutu).

### Web Build

Oyunu web tarayıcısında oynatmak için dışa aktarılabilir (WebGL 2.0 gerekli — Chrome, Firefox veya Edge önerilir).

#### Godot Editöründen Dışa Aktarma
1. Projeyi Godot 4.8.0-rc3 ile açın.
2. **Project > Export** menüsüne gidin.
3. **Web** ön ayarını seçin.
4. **Export** düğmesine tıklayın ve çıkış dosyası olarak `build/Web/index.html` seçin.

#### Komut Satırından Dışa Aktarma
```powershell
# Proje klasöründen
.\Godot_v4.8.0-rc3_win64.exe --headless --path . --export-release "Web" build/Web/index.html
```

#### Yerel Olarak Çalıştırma
Dosyaları HTTP üzerinden sunmanız gerekir — `index.html` dosyasını `file://` üzerinden doğrudan açmak WASM/CORS kısıtlamaları nedeniyle çalışmaz.

```powershell
cd build/Web
python -m http.server 8000
```

Ardından şu adresi açın: `http://localhost:8000/build/Web/index.html`

#### GitHub Actions
İş akışı (workflow) her `main`/`master` itişinde Web derlemesini otomatik olarak yapar, `godoFPS-web.zip` dosyasını **Releases** sayfasına yayınlar ve build'i **GitHub Pages**'a deploy eder — https://tbagriyanik.github.io/godoFPS/ adresinden doğrudan oynayabilirsiniz. Kendi sunucunuzda çalıştırmak için zip dosyasını indirin, çıkartın ve yukarıdaki gibi klasörü sunun.

### Windows Build

Windows dışa aktarımı iki dosya üretir: `Game.exe` (Godot çalışma zamanı) ve `Game.pck` (paketlenmiş oyun verileri). Oyunu çalıştırmak için her ikisi de gereklidir.

#### GitHub Releases'dan İndirin
1. GitHub'daki **Releases** sayfasına gidin.
2. En son sürümün varlıklarını indirin:
   - `godoFPS-windows.exe` → `Game.exe` olarak yeniden adlandırın
   - `godoFPS-windows.pck` → `Game.pck` olarak yeniden adlandırın
3. Her iki dosyayı aynı klasöre koyun.
4. `Game.exe`'ye çift tıklayarak oyunu çalıştırın.

`.pck` dosyası tüm oyun kaynaklarını içerir (sahneler, betikler, shader'lar, sesler). `.exe` dosyası, iki dosya yan yana olduğunda `.pck` dosyasını otomatik olarak yükler.

#### Godot Editöründen Dışa Aktarma
1. Projeyi Godot 4.8.0-rc3 ile açın.
2. **Project > Export** menüsüne gidin.
3. **Windows Desktop** ön ayarını seçin.
4. **Export** düğmesine tıklayın ve çıkış dosyası olarak `build/Windows/Game.exe` seçin.
5. `Game.pck` dosyası `.exe` dosyasının yanında otomatik olarak oluşturulur.

#### Komut Satırından Dışa Aktarma
```powershell
# Proje klasöründen
.\Godot_v4.8.0-rc3_win64.exe --headless --path . --export-release "Windows Desktop" build/Windows/Game.exe
```

#### GitHub Actions
İş akışı (workflow) her `main`/`master` itişinde Windows derlemesini otomatik olarak yapar ve `godoFPS-windows.exe` ve `godoFPS.pck` dosyalarını **Releases** sayfasına yayınlar.

### QA / Regresyon

Değişiklikler sonrası test akışı için [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) dosyasına bakın. MCP smoke akışı (editor_state → project_run → logs_read → editor_screenshot → project_manage stop) ve manuel regresyon kontrol listesi burada toplanmıştır.

### Lisans

Bu proje açık kaynaklıdır; eğitim ve oyun geliştirme amaçlı kullanılabilir.

---

[🇬🇧 Read this in English](README.en.md)
