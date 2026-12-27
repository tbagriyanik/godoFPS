# godoFPS v3.4

[![Godot](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Sürüm](https://img.shields.io/badge/sürüm-3.4-orange)](https://github.com/tbagriyanik/godoFPS/releases)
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

### Şehir simülasyonu

- Hareketli otomobiller, otobüsler ve kaldırımlarda yürüyen yayalarla yaşayan şehri keşfedin.
- Araçlar çarpışmalardan kaçınır, yayalar için fren yapar; gece far, fren, geri vites ve dönüş sinyallerini kullanır.
- Trafiği algılayan araçlar asla geri gitmez veya U dönüşü yapmaz; ayrı bir trafik beyni takip mesafesi, trafik ışıkları, ışıklandırılmamış kavşaklarda geçiş hakkı ve acil araç önceliğini yönetir.
- Yayalar yakındaki araçlara yol verir ve durup kısa iki dilli sohbetler edebilir.
- Yayalar ve şehir hayvanları kendi rotalarını ve kişiliklerini korur, birbirlerinin çevresinden yön değiştirir; araçlar hayvanlara da yol verir.
- Yapay zekâ Otomatik veya Açık iken ayarlanan Ollama modeli, yaya, hayvan ve sürücülerden oluşan küçük gruplara aralıklı ve sınırlı hedefler önerir. Ollama erişilemezse yerel davranış sürer; güvenlik ve hareket oyunun denetimindedir.
- Şehir otobüsü ayrıntılı düşük poli gövdeye, yolcu kapılarına, bölmeli camlara, aynalara, tavan ekipmanına ve LED hat tabelasına sahiptir.

## Yenilikler (v3.4)

- **Yeni yapılar — zemin, kapı ve pencere:** Üs inşasına üç yeni parça eklendi. Zemin (4 odun, 2 taş) 3x3 m ahşap-taş platform oluşturur; kapı (6 odun) menteşeli kanadıyla açılıp kapanır; pencere (4 odun, 2 taş) yarı saydam cam kanadıyla açılan bir duvar sağlar. Kapı ve pencere mevcut bir duvarın yerine konduğunda o duvar otomatik kaldırılır.
- **İnşa iyileştirmeleri:** Yerleştirme önizlemesi (ghost) artık `Q`/`E` veya fare tekerleğiyle 45° adımlarla döndürülür. Duvarlar yakındaki duvarların uçlarına otomatik hizalanır (snap); diğer yapılar mevcut yapıların üzerine de yerleştirilebilir. İnşa paneli sol kenara taşındı ve tekerlek yapı türleri arasında geçiş yapar; inşa modunda `E` artık etkileşim değil döndürmedir.
- **Yapı düzenleme:** Mevcut bir yapıya `E` ile basarak yeniden konumlandırabilirsiniz. Düzenleme kaynak harcamaz, iptal edilirse yapı eski yerine geri kurulur ve düzenleme sırasında otomatik kayıt gelse bile yapı kaybolmaz.
- **İnşa geri bildirimi:** Panel maliyeti mevcut / gereken olarak gösterir, eksik kaynaklar kırmızı işaretlenir ve başarısız yerleştirme denemesinde eksikler toast ile bildirilir. Yerleştirilen yapı, otomatik kayıt aralığı beklenmeden anında diske kaydedilir.
- **Hayvanlar arası avcı/av ilişkileri:** Yeni `animal_relations.gd` tablosuyla kurtlar, yabani köpekler, ayılar, yılanlar, kediler, örümcekler ve martılar doğal avlarını kovalar; köpek gibi bazı türler yalnızca kovalayıp zarar vermez. Savaşan hayvanların üzerinde şimşek simgesi belirir, yakın mesafeden saldırı sesleri duyulur ve hedefe yetişemeyen kovalayan bir süre sonra vazgeçer. Martılar yengeç ve ördeklere dalış yapar.
- **Çiftlik hayvanları:** Koyunlar çiftlikteki yem ve su kaplarına kendileri yürür, kalabalık yapmayan kabı seçer ve kabı yavaşça tüketir. Bekçi köpeği oyuncu uzaktayken çit dışındaki bekleme noktasında durur.
- **Seren'in çiftlik yardımı:** Üs inşa etmeye başladığınızda Seren çiftliğe gider; hazır ekinleri toplar, yem ve su kabını çantanızdan yem almadan doldurur ve gece önce evine döner.
- **Seren ile köpek etkileşimi:** Yeni diyalog seçenekleriyle bekçi köpeğe elma veya et ver, onu öp veya çiftliğe geri çağırabilirsiniz.
- **İnşa girdisi ve imleç:** İnşa paneli açıkken fare/klavye girdileri tüketilir; tıklamalar oyun eylemlerini tetiklemez. Tür seçimi paneli kapatır; `Z`/`C` ile yapı türü dönderilir. Yerleştirme/düzenleme sırasında imleç görünür ve yerleştirme önizlemesi (ghost) fareyle takip eder; inşa modundan çıkarken imleç yeniden kilitlenir.
- **Maden örümcekleri:** Örümcekler artık su ve ateş gibi tehlikeleri önceden algılayıp güvenli alternatif yönler seçer; alarm davranışı ve çatışma göstergesi eklendi.
- **Kayıt sistemi genişlemesi:** 3 kayıt yuvası menüdeki düğmeyle seçilebilir; her yuvanın kendi kayıt ve yedek dosyası vardır. Ev kapısının konumu, oda/çatı lambalarının parlaklığı, kamp ateşlerinin durumu, dron pili/suyu ve tüm sandık içerikleri artık kaydedilip geri yüklenir. Şehir veya madenden dönüşte eski disk kaydı güncel durumun üzerine yazılmaz. Şifalı iksir artık zehri de temizler.
- **Menü ekstraları:** Ayarlar menüsünde FPS sayacı gösterilir; inşa paneli açıkken `Esc` yalnızca paneli kapatır, duraklatma menüsünü açmaz.

## Yenilikler (v3.1)

- **Kılıç:** Kılıç sola doğru sallanır ve daha seri ve hızlı. Gül, Şirin, Tacir, Mağara ve Barbar kılıçla vurulduğunda taş ve ok gibi uyarı ve dürtülme tepkisi verir.
- **Kayadan taş:** Büyük kayalarda `E` ile taş toplanır. Ağaçlar yalnızca odun ve meyve verir. Atılan taşlar artık şehir araçlarıyla çarpışır ve onları iter.
- **Bırakılan eşyalar:** Bırakılan eşya ileriye, güvenli bir yere atılır ve 2 saniye boyunca tekrar alınamaz.
- **Keşif noktaları:** Keşif noktaları kapatıldı ve haritada görünmüyor.
- **Karakter sohbetleri:** Karakterler kişiliklerini korur, önceki sohbetleri hatırlar ve konuşmayı doğal biçimde sürdürür. Gerçek bir insan gibi konuşurlar; telefon sohbetleri de aynı kurala uyar.
- **Çeviriler:** Üs inşaatı, üretim, kapı, gizli bölge, yükleme ve yalnızca drone ile ulaşılan hazine mesajları artık hem Türkçe hem İngilizce.
- **Yeniden yazılan şehir trafiği:** Araçlar asla geri gitmez veya U dönüşü yapmaz. Yeni `city_traffic_brain.gd` akıllı sürüş takibini (IDM), durma çizgisi ve trafik ışıklarını, ışıklandırılmamış kavşaklarda ilk gelen ilk geçer kuralını (aynı anda gelenlerde rastgele öncelik) ve siren önceliğini yönetir; swept-box kontrolleri ve dinamik takip mesafesiyle çarpışma engellenir. Tıkanıklıkta sadece fren yapılır.
- **Yaya ulaşımları:** Yayalar artık taksiye binmez veya ışınlanmaz — uzak hedeflere koşar ya da sprint atar. Oyuncu itmesi, kaçış ve bank dönüşleri yayaları sıçratmadan yumuşakça hareket ettirir; bank oturma da artık ışınlanma yapmaz.
- **Kaldırım ve park sohbetleri:** Yan yana duran yayalar artık kaldırımda ve parkta sohbet edebilir — bankta oturanlar ve dinlenenler sohbete en yatkın olanlardır. Geçen trafik sohbeti engellemez; yalnızca hemen yanındaki araç engeller.
- **Tacir Eren:** Artık kaybolup başka yerde belirmez. Gündüzleri haritada yürüyüp koşarak dolaşır, gece olduğu yerde gizlenir ve sabah aynı noktadan devam eder; tehlikeli bölgelerden (su, ateş, çiftlik) ışınlanmadan yürüyerek çıkar.
- **Bekçi köpeği çağırma:** Köpeği devriye veya kovalamacadan ıslıkla geri çağırmak için `R` tuşuna basın (yeni ıslık sesi). Çiftlik sınırını umursamaz, her yerde peşinizden gelir ve nehirleri köprüden geçerek — ışınlanmak yerine koşarak — size ulaşır. Yakındaki tehditlere ısırmaya devam eder.
- **Köprü geçişleri:** NPC'ler, hayvanlar ve tacir artık köprü güvertesi ve rampalarında yürür (`_walk_height`); nehir kenarında kalmak yerine köprüden karşıya geçebilirler.
- **Mağara NPC'si:** Gece yerine sabit hızda ve yürüme animasyonuyla görünür şekilde yürür; kayma veya ışınlanma yok.
- **Doğal NPC hareketleri:** Tacir, Seren, mağara NPC'si ve şehir yayaları artık dönüş veya hız değişimlerine ani geçiş yapmaz — sınırlı dönüş hızı ve ivme ile yürüme, koşma, durma ve U dönüşlerine yumuşakça girer (yeni `npc_locomotion.gd`); yürüme animasyonu oynatma hızı da yumuşatıldı.
- **Arayüz mikro animasyonları:** Yeni `ui_anim.gd` ana menü, ayarlar, şehir duraklatma menüsü, envanter, sandık, takas, üretim/üs kurma, NPC diyaloğu, kız arayüzü, telefon, yapay zekâ diyaloğu, harita katmanı (`M`) ve hızlı çark genelinde belirme, sarsıntı, kayma ve sönüm geçişleri ekler.
- **Hızlı çark:** Son sektör her zaman **İptal**'dir, karartma fonu belirir ve çark açılıp kapanırken animasyonlu geçiş yapar.
- **Temizlik:** Kullanılmayan `npc_poison` tuş bağlaması kaldırıldı; arayüz ikonları ve NPC modelleri artık `ResourceLoader` ile yükleniyor, bu da dışa aktarılan derlemelerde ikon sorununu çözüyor.

## Son Geliştirme Güncellemeleri (v3.5)

### Seren'in Geliştirilmiş Çiftlik Görevleri
- **Artırılmış Taşıma Kapasitesi**: Seren artık maksimum 20 adet ürün taşıyabilir (patates + mısır + süt toplamı)
- **Patates ve Mısır Hasadı**: Seren tarladaki ürünleri toplar (her seferinde 2 adet)
- **Süt Sağımı**: Seren süt kovasını doldurur ve sütü biriktirir
- **Evdeki Sandığa Taşıma**: Ürünler 8 adet üzerinde veya gün bitince eve gidip sandığa boşaltır
- **Kapı Kontrolü**: Seren eve girerken kapıyı açar, çıkarken kapatır; çiftlik çit kapısını da yönetir

### Koyun ve Yem/Su Seviyesi Kontrolü
- **%50 Kuralı**: Koyunlar su ve yem seviyeleri %50 üzerinde ise bu görevlere gitmez
- **Otomatik Görev Bırakma**: Seviye %50'ye ulaştığında koyunlar görevi bırakır

### İnşa Sistemi İyileştirmeleri
- **Kapı Maliyeti**: Kapı artık sadece 6 odun gerektiriyor (demir kaldırıldı)
- **Demir Kaynağı**: Oyunda demir kaynağı yok; sadece Bolt ile demir ürünleri üretilir

### Build Menü Kontrolleri
- **Yerleştirme**: Enter veya sol tık ile onayla
- **İptal**: Esc, sağ tık veya sol tık (panel açıkken)
- **Döndürme**: Q/E veya fare tekerleği
- **Tür Değiştirme**: Z/C veya fare tekerleği
- **Düzenleme**: B tuşu ile mevcut yapıyı seç

### Yapı Maliyetleri
| Yapı | Maliyet | Seviye |
| --- | --- | --- |
| Duvar | 5 odun | 1 |
| Yer | 4 odun, 2 taş | 1 |
| Kapı | 6 odun | 1 |
| Pencere | 4 odun, 2 taş | 1 |
| Çatı | 8 odun | 1 |
| Sandık | 10 odun | 2 |
| Yatak | 12 odun | 2 |
| Savunma kulesi | 15 odun, 10 taş | 3 |
| Çalışma masası | 10 odun, 5 taş | 3 |
| Fırın | 15 taş, 10 odun | 3 |
| Demirci | 20 taş, 10 odun | 4 |

## Son Geliştirme Güncellemeleri

- **İnşa modu geri bildirimi:** İnşa panelinde kaynak maliyeti artık mevcut / gereken olarak gösteriliyor. Eksik kaynaklar kırmızı işaretleniyor, yetersiz kaynakta yerleştirme önizlemesi (ghost) kırmızı görünüyor ve yerleştirme denemesinde eksik kaynaklar toast ile bildiriliyor.
- **Gece tehdidi uyarısı:** Geceye 45 dakika kala HUD’da geri sayım gösteriliyor. Gece sırasında saldırı durumu ve güvenli bölge bilgisi (kamp ateşi yakını / dışı / aktif ateş yok) oyuncuya bildiriliyor.
- **İlk dakika rehberi:** Yeni oyuncular için HUD checklist eklendi: odun topla → kamp ateşi yak → et pişir → ilk yapıyı yerleştir. Adımlar mevcut oyun durumuna göre otomatik işaretleniyor.
- **Renkten bağımsız etkileşim vurgusu:** Etkileşim hedeflerinde renk vurgusuna ek olarak ◆ E işaretçisi, outline ve hafif bob/ölçek animasyonu gösteriliyor.
- **Drone görev geri bildirimi:** Drone HUD’unda aktif yangın ve söndürülen yangın sayacı gösteriliyor; yangın söndürüldüğünde kısa ödül/geri bildirim veriliyor.
- **Ollama sohbet UX:** NPC sohbetinde Yazıyor... durumu, zaman aşımı/bağlantı hatası açıklaması ve model/Ollama hazır değilse kurulum yönlendirmesi (ollama pull <model> dahil) eklendi.
- **Kayıt güvenliği:** 3 kayıt yuvası, slot bazlı kayıt/yedek dosyası, menüden slot seçimi ve otomatik kayıt bildirimi eklendi.
- **Performans (ilk geçiş):** Uzak araçlar ve hayvanlar için mesafe bazlı LOD/throttle eklendi; biriken delta korunarak hareket dengesi korundu.

## Yenilikler (v3.3)

- **Şehir trafik tıkanıklığı düzeltmeleri:** Araçlar artık meşgul kavşakları algılar ve çapraz trafiği görmezden girerek içeri girmez. Kavşak bekleme süresi 4 saniye sonra zaman aşımına uğrar, böylece karşıdan gelen araçlar birbirini süresiz engellemez. Tıkanıklık algılaması daha erken (0,5 s) devreye girer ve akıllı rota olmasa da çalışır — araçlar arkasının temiz olduğu halde güvenli geri çıkar. Kavşaklarda sollama devre dışı bırakılarak kilitlenmeler önlenir.
- **Meyve dengeği:** Ağaçlar artık 24 yerine 8 elma bırakır; meyve aşırı birikmez.
- **Kılıç ve kutu:** Kutulara ve fiziksel nesnelere kılıçla vurulma ile ilgili itme kuvveti azaltıldı (hafif 3,0→1,5, ağır 7,5→3,5; ağır yukarı itme 3,0→1,2), bu sayede kutular haritada uçup gitmez.
- **Ağaç çarpışması:** Ağaç gövdesi çapı arttırıldı (0,28→0,5 m), böylece ağaçlar odun ve meyve için güvenilir şekilde alınabilir.
- **Şehir dışı yaşam simülasyonu:** NPC'ler, oyuncu şehir dışında iken gündelik rutinleri, açlık, yorgunluk, sosyal ilişkileri ve gossiyi sürdürür. Durum şehir giriş/çıkışında aktarılır.
- **Şehirde silah tekerleği:** Şehir içinde fare tekerleği ile silah değişimi devre dışı (sadece direksiyon); şehir dışında normal çalışmaya devam eder.

## Yenilikler (v3.0)

- **Çanta ağırlığı düzeltildi:** Çantadaki tüm eşyalar envanterle aynı ağırlık tablosunu kullanır. Taş (her biri 3 kg) envanter listesinde olduğu için görünür ve bırakılabilir. Toplam ağırlık ve çanta çubuğu gerçek içeriği gösterir; kapasite değişince çubuk da güncellenir.
- **Tacir satış listesi:** Tacir Eren'in satış listesinde yalnızca elinizde birden fazla adedi olan eşyalar görünür.
- **Şehir aydınlatması:** Şehirdeki gölgeli alanlar için minimum ortam ışığı eklendi; gündüz çok karanlık görünmezler.
- **Godot 4.8-stable:** Proje ve CI derlemeleri Godot 4.8-stable kullanır. macOS derlemesi `macos.arm64` paketini indirir.
- **Kararlılık düzeltmeleri:** Üs kurma, tarla, keşif noktası, hızlı çark ve görev kodlarındaki editör hataları giderildi.
- **Kayıt yedeği:** Kayıtlar yedek kopyayla yazılır; ana dosya bozulursa yükleme yedeğe döner.
- **Dünya seed'i:** Prosedürel dünya seed'i kaydedilir; oyun yeniden yüklenince aynı harita oluşur.
- **Etkileşim:** NPC, konteyner, eşya toplama ve portal etkileşimleri tek ortak yoldan çalışır.

## Yenilikler (v2.6)

- **Akıllı şehir trafiği ve rota değiştirme:** Araçlar tıkanıklığı algılar, arkası boşsa güvenli geri manevra yapar ve 3x3 şehir ağı üzerinde daha sakin yan sokaklara rota değiştirir.
- **Araç ışıkları:** Otomobillerde ve otobüste gece otomatik yanan farlar (`SpotLight3D` huzmesiyle), fren/stop lambaları, geri vites lambaları ve yanıp sönen dönüş sinyalleri eklendi.
  Hazır otomobil modellerinde bu efektler orijinal lamba yüzeylerinde gösterilir; sinyal ve geri vites ışıkları bu yüzeylerin bölümlerini aydınlatır.
- **Geliştirilmiş otobüs modeli:** Lacivert-altın transit şerit, panoramik ön cam, silecekler, `01 SEHIR` LED hat tabelası, yan dikiz aynaları, yolcu kapıları, bölmeli camlar ve tavan klima üniteleriyle yeniden modellendi.
- **Yaya ve sürücü sohbeti:** Birbirine yaklaşan yayalar durup yüzlerini birbirine dönerek TR/EN `Label3D` konuşma balonlarıyla sohbet eder; yakın araçlara yol verir, sürücüler de tıkanıklıkta veya yol verirken kısa mesaj gösterir.

## Yenilikler (v2.5)

- **Karakter yapay zekâsı:** Gül Ana, Şirin Dayı, Tacir Eren, Seren ve şehir görevlisiyle diyalog menüsündeki "Yapay zekâ ile konuş" seçeneğinden serbest sohbet edebilirsiniz. Hikâye diyalogları, görev verme ve ödüller klasik akışta kalır.
- **Yerel model (Ollama):** Sohbet, bilgisayarınızda çalışan [Ollama](https://ollama.com/) sunucusunu kullanır. Ayarlar menüsündeki **Karakter Yapay Zekâsı** bölümünden mod (Otomatik, Açık, Kapalı), model (`qwen3:4b`, `qwen3.5:4b`, `deepseek-r1:8b`, `llama-3.1-swallow-8b`) ve yanıtları sesli okutma seçeneğini belirleyebilirsiniz.
- **Karakter hafızası:** Her karakter oyuncuyla yaptığı son 12 mesajı hatırlar. Oyun durumu (çanta, can, gün, aktif görev, hikâye ilerlemesi) da yanıtlara bağlam olarak verilir; karakterler eşya, para veya görev vermez.
- **Örümcek sayacı:** Madende öldürülen örümcekler ana dünyadaki sayaca aktarılır. Ayı arenasını açmak için gereken üç örümcek öldürmesi madende de ilerler.
- **Yeni sesler:** Müzik ve ortam sesleri CC0 lisanslı kaynaklardan alındı. Adım, kapı, kuş, köpek ve toplama efektleri eklendi; dron için ayrı bir motor sesi kullanılır.
- **Arayüz:** Menü ve HUD ikonları SVG tabanlıdır. Menü, diyalog ve AI panelleri açıkken fare imleci görünür kalır.

### Yapay zekâ sohbetini kurma

1. Ollama'yı kurun ve çalıştırın. Varsayılan adres `http://127.0.0.1:11434` adresidir.
2. Seçtiğiniz modeli indirin, ör. `ollama pull qwen3:4b`.
3. Oyunda **Ayarlar > Karakter Yapay Zekâsı** bölümünden modu **Otomatik** veya **Açık** yapın ve modeli seçin.
4. Bir karakterle konuşun, **Yapay zekâ ile konuş** seçeneğini seçin ve soru yazın ya da hazır sorulardan birini tıklayın. Paneli `Esc` ile kapatın.

Ollama kapalıysa veya model kurulu değilse panelde hata mesajı görünür; oyunun geri kalanı klasik diyaloglarla çalışmaya devam eder. **Kapalı** modda Tacir Eren'in menüsündeki "Sohbet" seçeneği klasik sohbete döner. Ollama adresi, kayıt dosyasındaki `[settings]` bölümünde `ai_url` anahtarıyla değiştirilebilir.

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
| `R` | Bekçi köpeğini çağırma |
| `M` | Tam ekran haritayı açma/kapatma |
| `V` | Mini haritayı açma/kapatma |
| `Esc` | Açık arayüzü kapatma |

## Kullanım ve oynanış

### Oyuna başlama

1. Yeni oyun için **Başla**, son kaydı yüklemek için **Devam Et** seçeneğini kullanın.
2. **Ayarlar** menüsünden Türkçe veya İngilizceyi seçin; fare hassasiyetini, görüntü seçeneklerini ve müzik, efekt, ortam ses seviyelerini ayrı ayrı ayarlayın.
3. Oynarken HUD'ı takip edin: can, çanta kapasitesi, açlık, susuzluk, pusula, aktif görev ve etkileşim uyarıları ekranda gösterilir.
4. Etkileşim uyarısı çıktığında `E` tuşuna basın. Önce nesneye veya karaktere nişan alın; crosshair ve uyarı hedefi gösterir.

### İlk hayatta kalma döngüsü

Evin çevresinden odun, meyve ve et toplayın; büyük kayalarda `E` ile taş çıkarın. Ağırlık ve 24 yuvalı çanta sınırını kontrol etmek için `Tab` veya `I` ile envanteri açın. Açlıkta yemek yiyin, susuzluğu gidermek için su için veya suya girin; çiğ eti bozulmadan önce kamp ateşinde pişirin. Çanta doluysa yere düşen eşyalar yer açılana kadar dünyada kalır.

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
- **Yapı inşası:** Duvar, çatı, sandık, yatak, savunma kulesi, tezgâh, ocak ve demirci istasyonu yerleştirmek için `B` tuşuna basın. Her yapının malzeme maliyeti vardır.
- **Altın madeni:** Labirent şeklindeki madende her biri 250 altın içeren hazineler ve normal, hızlı ve güçlü varyantlarda örümcekler bulunur.
- **Telefon ve hikâye:** Telefonu `T` ile açın. Lore notları dünyada toplanır; 3 not bulunduktan sonra lore önbelleği belirir.
- **Yaban hayatı tehditleri:** Geceleri kurtlar ve yabani köpekler oyuncuyu kovalar; karanlık çöktüğünde silah ve zırhınızı hazır tutun.

### Kayıt ve ayarlar

Oynanış ve ayarlar `user://save.cfg` dosyasına kaydedilir. Kayıtta oyuncu konumu, envanter, can, silahlar, zırh, görevler, tarla ilerlemesi, dünya durumu, zehir etkileri, dil, ses seviyeleri, yapay zekâ ayarları ve karakter sohbet hafızası bulunur. Menüdeki kayıt/yükleme akışını kullanın ve kayıt işlemi sürerken oyunu kapatmayın.

## Kaynaktan çalıştırma

### Gereksinimler

- Godot 4.8.
- Forward Plus projesiyle uyumlu masaüstü renderer.
- Tarayıcı build'leri için WebGL 2.0.

Depoyu Godot'a import edip **Play Project** düğmesine basın. Ana sahne `res://main.tscn` olarak ayarlanmıştır. Proje Jolt Physics kullanır ve Dialogue Manager, Godot AI ve Godot Omni entegrasyonlarını içerir.

### Headless testler

```powershell
Godot_v4.8-stable_win64.exe --headless --path . -s res://tests/run_tests.gd
```

Bu testler dil anahtarlarını, kayıt/yükleme round-trip'lerini, ayarların kalıcılığını ve oyuncu durum anahtarlarının tutarlılığını kontrol eder. Tam editör, çalışma zamanı ve manuel regresyon akışı için [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md) dosyasına bakın.

## Dışa aktarma

GitHub Actions iş akışı Windows, Linux, macOS, Android ve Web paketlerini oluşturur. Başarılı Web build'leri GitHub Pages'e dağıtılır; release dosyaları [GitHub Releases](https://github.com/tbagriyanik/godoFPS/releases) sayfasında yayınlanır.

### Windows

Windows build'ini çalıştırmak için `godoFPS-windows.exe` ve `godoFPS-windows.pck` aynı klasörde bulunmalıdır:

```powershell
.\Godot_v4.8-stable_win64.exe --headless --path . --export-release "Windows Desktop" build/Windows/Game.exe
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
