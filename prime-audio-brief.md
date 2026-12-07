# prime-audio — X-Plane Sesli İletişim Sistemi: Mimari Brief ve Altyapı Özeti

> **Bu doküman nedir?** prime-xplugin monoreposu içine eklenecek yeni bir sesli iletişim
> plugini (çalışma adı **prime-audio**) için hazırlanmış bir brief'tir. Amacı, repoya
> erişimi olmayan bir tasarımla ilgili tartışmayı yürütecek tarafın (mimari plan ajanı),
> mevcut altyapıyı, istenen ürünü, şu ana kadar alınan saha kararlarını ve henüz
> karara bağlanmamış kritik noktaları **tek kaynaktan** görebilmesini sağlamaktır.
>
> **Önemli okuma notu:** Bu dokümanda "karar" olarak sunulan hiçbir madde bağlayıcı
> değildir. Kullanıcının tercihleri ve öneriler gerekçeleriyle listelenmiştir; kritik
> noktalar tartışılarak nihai tasarım dokümanı üretilecektir. Nihai plan,
> prime-xplugin repo yapısına uyarlanarak uygulanacaktır.
>
> Durum: Tasarım-öncesi brief (v1, 2026-12-04). Nihai plan henüz yok.

---

## 1. Bağlam ve Amaç

### 1.1 Depo bağlamı

prime-xplugin, bir uçuş simülatörü ekibinin X-Plane üzerine geliştirdiği tüm plugin ve
tool'ları tutan tek bir CMake monoreposudur (Windows-only, C++20, MSVC). Bu depo:

- Birden fazla X-Plane plugini (`.xpl`) ve çok sayıda harica Qt tool'u (`.exe`) barındırır.
- Ortak altyapılar üzerinden çalışır: plugin çatısı (core), tanılama loglaması (diaglog),
  UDP veri servisi (primedata), QML köprüsü (prime-qml), UDP link katmanı (UdpLink),
  konfigürasyon sistemi (features.json) vb.
- Yeni her yapının **mevcut yerleşim, isimlendirme, konfigürasyon, loglama ve build
  konvansiyonlarına birebir uyması** beklenir.

### 1.2 İstenen ürün: prime-audio

X-Plane tabanlı simülatörlerde **öğretmen (instructor), pilot, copilot ve diğer
katılımcıların sesli iletişimini** sağlayan ortak bir sistem:

1. **Ortak sesli konuşma (intercom):** Katılımcılar simülatör içi ve simülatörler arası
   sesli iletişim kurabilmeli (öğretmen ↔ pilot ↔ copilot ↔ gözlemci).
2. **Bus (ortak hat) modeli:** İletişim ayrı ortak kanallar ("bus") üzerinden yürür.
   Herkes istediği bus'a katılır; herkes herkesi kendi arasında duyar. Birden fazla bus
   eşzamanlı var olabilir (örn. "kabin", "telsim", "öğretmen hattı").
3. **Dinamik üyelik yönetimi:** İstenilen kişi istenilen hattan koparılabilir, istenilen
   hatta bağlanabilir (yetkili tarafından, örn. instructor). Kişi kendisi de
   katılabilir/ayrılabilir, kendi sesini kesebilir, kişi başına gain/mute uygulayabilir.
4. **Ses cihazı yönetimi:** Kullanıcı ses giriş/çıkış cihazını seçebilir. **Yeni bir cihaz
   takıldığında sistem onu otomatik olarak current (aktif) cihaz yapabilmelidir**
   (hotplug takibi + otomatik geçiş politikası).
5. **Client–host mimarisi:** Ortak buslar üzerinden çalışan, **esnek ve sağlam** bir
   client–host (katılımcı–sunucu) mimarisi. Sunucu tarafı (bus host) hafif, kurtarılabilir
   ve kurulumu zahmetsiz olmalı.
6. **Rol bazlı kontrol arayüzü:** Her katılımcı önündeki prime-audio panelinden kendi
   ayarlarını yönetir; instructor rolündeki kullanıcı tüm bus'ları ve katılımcıları
   yönetebilir (kişi koparma, bus kurma, bağlama vb.).

### 1.3 Kullanım ortamı ve ölçek

- **Ağ:** Yalnızca **LAN** (simülatör odası, kapalı/izinli yerel ağ). Internet üzerinden
  çalışma MVP'de hedef değil; ancak transport katmanının ileride internet senaryosuna
  taşınabilir olması **tercih edilir** (kapı açık kalsın).
- **Ölçek:** Mimari katı bir üst sınır koymasın; pratik kullanımda tek bus üzerinde
  **7–8 katılımcı**, bir odada birkaç bus bekleniyor. Mimari tensönü küçük
  onlarca katılımcıya kadar destekleyebilmeli.
- **Gecikme hedefi:** Net intercom hissi. LAN'da uçtan uca (mikrofon → hoparlör) ~30 ms
  altı hedef, mutlak üst sınır ~80 ms.
- **Kullanım biçimi:** Eğitim senaryoları (uçuş okulu / tipo öğretimi). Sürekli açık
  intercom + istenirse PTT (push-to-talk) modu.

---

## 2. Şu Ana Kadar Görüşülen Konular ve Tercihler (bağlayıcı değil)

Aşağıdaki maddeler bu brief'i hazırlayan taraf ile kullanıcı arasında konuşulmuş ve
yaklaşılan tercihlerdir. Nihai kararlar tasarımla tartışılarak verilecektir; her madde
için gerekçe ve alternatifler de yazılmıştır.

| # | Konu | Tercih (şimdilik) | Gerekçe | Alternatifler (açık) |
|---|------|-------------------|---------|----------------------|
| T1 | Ağ ortamı | **LAN-only**, transport soyutlamasıyla ileriye açık | Simülatör odası içi iletişim; cloud bağımlılığı (lisans, kesinti, veri çıkışı) istenmiyor; LAN'da <5 ms gecikme | Internet/WAN desteği ileride eklenir |
| T2 | Dış ses SDK'sı (Vivox vb.) | **Kullanılmaz** | Cloud servis zorunluluğu, lisans/opaklık, kapalı ağda çalışmama, gecikme. Kendi yığınımız LAN için daha sağlam ve sade | İleride gerekirse transport soyutlanmış olduğundan yeniden değerlendirilir |
| T3 | Deneyim | **Base 2D net intercom** çekirdekte; 3D pozisyonel ve radyo DSP'si **modüler** katman olarak sonradan | MVP odak; modülerlik istenildi | — |
| T4 | Fazlama | **Önce MVP çekirdek**, sonra modüler efekt geliştirmeleri | Risk azaltma | — |
| T5 | UI | **QML panel** (prime-qml altyapısıyla), rol bazlı: pilot kendi ayarları; instructor tüm bus/katılımcı yönetimi. Harici yönetim tool'u **şart değil** | Kullanıcı herkesin kendi panelinden yönetimini istiyor; yetkili işlemler rol ile çözülür | Instructor istasyonu için ayrı tool ileride eklenebilir |
| T6 | Debug aracı | `tools/` altına **voice-probe** tarzı bir test/izleme aracı (bus ve katılımcıları izleme, loopback ses testi) | Repo'daki primedata-probe kalıbına uygun; geliştirme ve saha teşhisi için değerli | — |
| T7 | Plugin yerleşimi | **Ayrı standalone plugin** (kendi `.xpl` dosyası), prime-general'ın içinde feature değil | Kullanıcı tercihi: izolasyon ve bağımsız yaşam döngüsü. **Bakınız K1: bu seçimin önemli bir teknik sonucu var (QML/Qt double-load), tartışılacak** | general içine feature olarak eklemek |
| T8 | Codec stratejisi | **MVP: ham PCM (48 kHz mono 16-bit, ~10 ms frame) + `IAudioCodec` arayüzü**; Opus sonradan modül | LAN'da bant genişliği sorunu yok (8 kişi tam mesh bile <1 MB/s); sıfır yeni bağımlılık; en düşük gecikme ve karmaşıklık | Opus baştan (12x bant tasarrufu, kayıp dayanımı, ama yeni bağımlılık) |
| T9 | Host modeli | Client–host: bir taraf bus sunucusunu (host) barındırır; client'lar bağlanır. Host yerleşimi **tartışılacak** (K3) | Kullanıcı isteği: "ortak buslar üzerinden client host mimarisi" | — |
| T10 | Üçüncü parti kütüphaneler | Yeni bağımlılık gerekiyorsa kabul edilebilir (kullanıcı serbest bıraktı); MVP hedefi **sıfır/yakın sıfır yeni bağımlılık** | Repodaki bağımlılık disiplini (COTS dizini + az sayıda kütüphane) | miniaudio/WASAPI/Opus tartışması K4'te |

---

## 3. prime-xplugin Mevcut Altyapı Özeti (tartışma tarafı için)

> Bu bölüm, repoya erişimi olmayan tarafın doğru mimari kararlar verebilmesi için
> gereklidir. Dosya/dizin referansları gerçek repo yapısından gelir. Amaç "bunu bil,
> bununla uyumlu tasarla"dir; prime-audio'nun bu altyapıdan **neyi kullanacağı/hangi
> noktalarda zorlanacağı** Bölüm 5'teki kritik noktalardır.

### 3.1 Build ve dağıtım iskeleti

- Root `CMakeLists.txt`: `prime_add_xplugin(plugin_name SOURCES ...)` fonksiyonu her
  plugini SHARED lib olarak tanımlar, `core/pluginmain.cpp`'yi otomatik ekler,
  çıktıyı `build/xplane-plugins/<plugin>/64/win.xpl` olarak üretir (X-Plane klasör
  konvansiyonu: her plugin klasöründe `win.xpl`), istenirse POST_BUILD'te
  `<X-Plane>/Resources/plugins/<plugin>/64/` altına kopyalar.
- Build seçenekleri: `PRIME_XPLUGIN_BUILD_DATAREF / GENERAL / QML / PRIMEDATA /
  CALIBRATOR / IO_SIMULATOR / CLS_SIMULATOR / TESTS` + ASAN/STRICT/HARDEN/ANALYZE.
  Yeni plugin için yeni bir `PRIME_XPLUGIN_BUILD_*` opsiyonu + `add_subdirectory`
  eklenir.
- Windows-only: Win32 dışı platformda build kasıtlı olarak FATAL_ERROR verir. XPLM SDK
  `$ENV{HVL_SIM_COTS_DIR}/XPLM` altından linklenir (`XPLM_64.lib`).
- Her build'de `buildinfo.h` üretilir (git hash, build zamanı) — sadece `pluginmain.cpp`
  include eder.
- Derleyici: MSVC, C++20, opsiyonel `/W4 /WX`, `/sdl /guard:cf`, `/analyze`, ASAN.

### 3.2 Plugin çatısı (`core/`, static lib `prime-xplugin-core`)

- `prime::Plugin` soyut tabanı: `onStart/onStop/onEnable/onDisable/onReceiveMessage`;
  loglama (`writeLog/writeError/writeWarning/writeEvent` → XPLMDebugString + diaglog).
- Her plugin `Plugin* prime::createPlugin()` fabrikasını implement eder;
  `core/pluginmain.cpp` (her pluginde derlenir) X-Plane export'larını (XPluginStart/…)
  bu fabrikaya bağlıdır. Ayrıca: vectored-exception crash handler (minidump →
  `%LOCALAPPDATA%/prime/logs/<signature>_crash_*.dmp`), diaglog init,
  enable/disable sırasında hang-watchdog.
- Plugin imza konvansiyonu: `com.havelsan.dataref`, `com.prime.general` şeklinde.
- `core/flightloop.h`: RAII `XPLMFlightLoopCallback` sarmalayıcısı
  (`setCallback/setFaultHandler/scheduleEveryFrame/scheduleWithInterval/pause`).
- `core/window.h`: tam özellikli X-Plane pencere sarmalayıcısı (draw/mouse/wheel
  callback'leri, pop-out native pencere, always-on-top, tam ekran).
- `core/faultguard.h`: SEH + istisna koruması; `FaultKind::eException/eAccessViolation`.
- `core/hangwatchdog.h`: enable/disable askıda kalma koruması.

### 3.3 general plugini ve feature sistemi (baştan sona "referans mimari")

`general/` en büyük pluginidir ve **feature kapsayıcısı**dır: cls (kontrol yükü PLC),
io (IO PLC panelleri), map, editor, panels, qml, gns/gns2, glasscockpit, mfd_buttons,
data (primedata sunucusu). Öne çıkan altyapı:

- `IFeature` sözleşmesi (`general/feature.h`): `onStart(Plugin*)`, `onStop`, `onEnable`,
  `onDisable`, `onConfigure(const nlohmann::json&)` (her enable'dan önce features.json'daki
  kendi bölümü verilir), `onAircraftChanged`, `onEmergencyStop() noexcept`,
  `getMenuItems()`, `reportFault(FeatureFault)`.
- `FeatureManager` bir **supervisor**'dur: feature başına durum makinesi
  (stopped/running/faulted/dead), restart politikası (backoff 1,2,5,10,30 s; 600 s
  penceresinde max 5 restart), X-Plane menüsü, yönetim paneli penceresi,
  `prime/general/reload_config`, feature başına durum dataref'leri ve komutları:
  - `prime/general/feature/<ad>/state|restart_count|last_error_code` (dataref),
  - `prime/general/restart_feature/<ad>`, `enable_feature/<ad>`, `disable_feature/<ad>`
    (komut).
- `DatarefPublisher` (`general/datarefpublisher.h`): plugin içi değişkenleri dataref
  olarak yayınlar. **Desteklenen tipler: int, float, yazılabilir int, yazılabilir float
  dizi, int dizi. STRING/byte-array tipi YOK** (prime-audio için önemli kısıt — bkz. K2).
- `UdpLink` (`general/udplink.h`): boost::asio UDP, ayrılmış TX/RX thread'leri, Windows
  high-res timer ile hız kadansı, link-valid histerezisi, ICMP/ARP bazlı link teşhisi
  (`general/linkdiag.h`), CSV dump, ileri-socket (mirror). cls ve io feature'ları bunu
  kullanır.
- `SoundManager` (`general/soundmanager.h/.cpp`): OpenAL (al/alc) ile WAV çalma + uyarı
  sesleri için öncelik arbitratörü (AuralMessage). **Dikkat: henüz hiçbir CMakeLists'e
  eklenmemiş WIP kod.** Ses cihazı açma/context sahipliği kalıbı için fikir verir.
- `configpaths.h`: `%LOCALAPPDATA%/prime/{config,logs,state,cache}` dizin sözleşmesi.
- `windowstate.h`: pencere yerleşimini `%LOCALAPPDATA%/prime/state/windows.json`'da
  saklar.
- `jsonread.h`: aralık kontrollü, satır bazlı uyarılı JSON okuyucu.

### 3.4 primedata veri servisi (`shared/primedata` + `proto/primedata.proto`)

- **Amaç:** Başka programlar (QML ekranlar, GNS .exe, probe toolu) X-Plane değerlerini
  dataref bilmeden UDP üzerinden okuyup yazsın.
- **Protokol:** Protobuf, package `prime.primedata`, `optimize_for = LITE_RUNTIME`.
  `Envelope { oneof body: Hello | Welcome | Heartbeat | Subscribe | Unsubscribe | Frame |
  Write | Command | Request | Response | Notice | Ack }`. UDP; client varsayılan port
  **49200**; hello/heartbeat 1 sn, timeout 3 sn, güvenli (reliable) zarflar 200 ms'de
  bir retransmit (max 25 deneme); request/response RPC (terrain, manyetik sapma, FMS
  oku/yaz, sim info).
- **Transport soyutlaması:** `Transport` / `ServerTransport` arayüzleri (UDP
  implementasyonları mevcut; başka transport takılabilir).
- **Sunucu:** `data` feature'ı (general içinde) primedata::Server'ı flight loop'tan
  poll'lar; abonelik başına hz planlama (0.1–60 Hz), 1200-byte parçalara bölme, varsayılan
  16 client, bind varsayılan `127.0.0.1` (LAN için `0.0.0.0` yapılabilir).
- **Registry:** `config/primedata/registry.txt` — satır formatı
  `name id type hz access dataref [convert]` ve `command <ad> <id> send|observe <komut>`.
  Build sırasında `cmake/primedataregistry.cmake` `registry.h` + `registrysources.h`
  üretir. Registry'de zaten telsiz COM/NAV değerleri (id 1301–1309, 2301–2343) ve
  `power.audio1/audio2`, `breakers.audio1/audio2` var — ses/COM ile ilgili önceki
  emsaller.
- **StoredData tip varyantı:** `monostate | double | int64 | bool | string | vector<float>
  | vector<int32>` — yani protokol düzeyinde **string ve int32 dizi taşınabiliyor**,
  ancak sim tarafına bağlama (SimSource) dataref tipleriyle sınırlı (bkz. 3.5).
- **Client (`shared/primedata/client.h`):** id bazlı abonelik, per-value hz, stale
  takibi, generation'lı frame birleştirme, `ValueRef<T>` şablonu (desteklenen T: sayılar,
  bool, string, vector<float>, vector<int32>).

### 3.5 SimSource: registry ↔ sim bağlama

- `SimSource` arayüzü (`shared/primedata/simsource.h`): `read(id, StoredData&)/write(id,
  data, index)/command(id, phase)` — X-Plane tarafında dataref'lere çevrilir
  (`XPlaneSimSource`, general'in data feature'ında).
- Sonuç: **primedata üzerinden taşınan her değer, sim tarafında bir dataref'e bağlanır.**
  Plugin'ler kendi custom dataref'lerini yayınlar (dataref'ler plugin'ler arası globaldir,
  `XPLMFindDataRef` ile erişilir), registry bu dataref'lere isim verir; böylece QML ve
  tool'lar prime-audio'nun değerlerine erişebilir.

### 3.6 QML köprüsü (`qml/` → `prime-qml.dll`) ve QML panel kalıbı

- `prime-qml.dll` bir X-Plane plugini **değildir**: Qt 6.8.3 (Core/Gui/Qml/Quick) ile
  derlenen Qt Quick render köprüsüdür. `QQuickRenderControl` + paylaşılmış OpenGL context
  ile QML sahnesini OpenGL texture'a çizer; X-Plane penceresi içine `QmlSurface` ile
  basılır.
- C API (`qml/qmlbridgeapi.h`, sürüm `kPrimeQmlApiVersion = 8`, sembol
  `prime_qml_api`): `mInitialize / mShutdown / mPump / mCreateView / mDestroyView /
  mRender(view, texture, …) / mMouse / mCreateDataView / mStartData(serverAddr, port,
  clientName) / mStopData / mReloadView / mCapture / mSync / mLayout …`
- Plugin tarafı bu DLL'i **kendi dizininden** `LoadLibraryExW` ile yükler
  (`general/qmlhost/qmlbridgeservice.h/.cpp` — tekil servis, Qt sürüm korumalı).
  **Önemli sonuç:** aynı X-Plane sürecinde ikinci bir plugin de kendi klasörüne
  prime-qml.dll + Qt DLL'leri koyarsa, Windows aynı adlı DLL'leri farklı yollardan iki
  kez yükler → **sürec içinde iki Qt örneği** riski (çakışan stateler, GL context
  sorunları). Standalone plugin kararıyla doğrudan ilgili — bkz. K1.
- QML feature kalıbı (`general/features/qml/qmlfeature.*`): `QmlSurface` + `prime::Window`
  + `WindowPersistence` + `FeatureCommands` + her frame `bridge.pump()` çağıran
  `FlightLoop`.
- **DataView kalıbı:** `mStartData` ile prime-qml.dll içinde primedata Client başlar;
  `mCreateDataView` ile açılan QML'e `prime-primedata-qt` kütüphanesi (`DataService` →
  `QQmlPropertyMap` `DataRoot`) bağlanır. QML tarafında okuma/yazma:
  `Xp.<grup>.<ad>.value` (örn. `Xp.aircraft.altitudeFt.value`) ve komut/write
  gönderimi. Glasscockpit PFD/MFD ekranları bu kalıpla çalışır.
- QML dosyaları deployment'ı: `qml/demo → qml-demo/`, `gns-qt/qml → gns-qml/`,
  `glasscockpit/qml → glasscockpit-qml/` plugin dizinine kopyalanır + windeployqt.
- Standalone QML geliştirme: `tools/qml-viewer` (QQuickView ile aynı QML'i masaüstünde
  gösterir), `tools/prime-gns` ve `tools/glasscockpit` (aynı QML + primedata bağlantısı).

### 3.7 diaglog tanılama sistemi

- Static lib `prime-diaglog` (spdlog tabanlı): dönen dosya logu
  `%LOCALAPPDATA%/prime/logs/<app>/<app>.log` (+ `.1.log`…`.9.log`, her biri 10 MB),
  rate limit, tekrar bastırma, 30 dk sonra debug→info düşüşü, session marker'ları.
- Kod sistemi: X-macro tablolar. `diaglog/errorcodes.h` ortak kodları + `Origin` enum'unu
  (eLocalCode, eLocalEnv, eConfig, eSim, eNetwork, eNetworkOrRemotePower, eRemoteApp,
  eRemoteDevice, eUnknown) tanımlar. Her kütüphane/plugin kendi tablosunu ekler
  (örn. `general/generalcodes.h`, aralık 2xxx–5xxx) ve
  `static_assert(codesAreUnique(...))` ile çakışma derleme zamanında yakalanır.
  Kodlar logda `E%04d` görünür.
- API: `diag::initialize(Options)`, `diag::report(CodeInfo, origin, component, details)`,
  `diag::message(level, component, text)`. Plugin tabanı `writeEvent/writeLog`
  sarmalayıcıları sağlar.

### 3.8 Konfigürasyon sistemi

- Ana konfig: `%LOCALAPPDATA%/prime/config/features.json` (repo şablonu:
  `config/features.example.json` — yoğun dokümante edilmiş; `features.set.json` sync
  scriptiyle itilir). Plugin her enable olduğunda ve `prime/general/reload_config`
  komutunda yeniden okunur.
- FeatureManager her feature'a JSON'unun kendi bölümünü `onConfigure` ile verir;
  okuma `jsonread.h` üzerinden (yanlış tip → Log.txt uyarısı, varsayılan kullanılır).
- Kalıcılık: pencereler `state/windows.json`; kalibrasyon `config/calibration/io.json`;
  uçak profilleri `config/aircraft/<Ad>.json`; metin konfiglerden kod üretimi (CAS
  mesajları, primedata registry).
- Yeni bir feature/plugin için: features.json'a yeni bölüm + (gerekirse) registry.txt'e
  yeni satırlar + yeni diag kod aralığı.

### 3.9 tools/ yapısı

- `prime_setup_tool(target)` (`tools/primetool.cmake`): çıktı `build/prime-tools/<ad>`,
  otomatik windeployqt. Ortak yardımcılar `tools/common` (toollog, windowstate).
- Mevcut tool'lar: `io-simulator`, `cls-simulator` (ham UDP taklidi), `prime-calibrator`
  (io link'in `forward_port` mirror'ını dinler, 30014), `primedata-probe` (primedata
  console clientı), `qml-viewer`, `prime-gns`, `glasscockpit`.
- Desen: tool ↔ plugin iletişimi ya **ham UDP** (iyi tanımlı wire format) ya
  **primedata** (registry değerleri/komutları) üzerinden.

### 3.10 Bağımlılıklar ve sürümler

- `$ENV{HVL_SIM_COTS_DIR}`: XPLM SDK, spdlog, protobuf (static, protoc sürüm eşleşme
  kontrolü), nlohmann json.
- `$ENV{BOOST_HOME}`: Boost 1.88 (yalnızca asio, header-only).
- Qt 6.8.3 (Core/Gui/Qml/Quick) — yalnızca QML kullanan hedeflerde; windeployqt ile
  dağıtım.
- Kullanımda olan portlar (çakışmama için): 49000 (X-Plane kendi UDP'si), 49200
  (primedata), 30004/30007 (io PLC), 30005/30006 (cls PLC), 30014 (calibrator forward).
- Testler: her kütüphanenin `tests/` altında X-Plane'den bağımsız unit testleri
  (`PRIME_XPLUGIN_BUILD_TESTS`). Örnek: `shared/primedata/tests`.

---

## 4. Önerilen Çözüm Taslağı (tartışma başlangıcı — karar değil)

Bu bölüm, tartışmanın sıfırdan değil somut bir temelden yürümesi için **bir öneri
tasanğıdır**. Her başlıkta alternatifler ve açık sorular vardır; nihai şekli Bölüm 5'teki
kritik noktalarla netleşecektir.

### 4.1 Yüksek seviye yapı

```
┌─────────────────────────────────────────────────────────────────────┐
│ X-Plane süreci                                                       │
│                                                                      │
│  prime-audio (standalone .xpl)        prime-general (.xpl)           │
│  ┌───────────────────────────┐        ┌────────────────────────┐     │
│  │ VoicePlugin (core/Plugin) │        │ data feature           │     │
│  │  ─ ses motoru yaşam       │◄──────►│  (primedata::Server)   │     │
│  │    döngüsü + faultguard   │ dataref│  (49200)               │     │
│  │  ─ device manager         │ +cmd   └──────────┬─────────────┘     │
│  │  ─ bus client (+host)     │                   │ primedata UDP     │
│  │  ─ mixer/jitter           │                   ▼                   │
│  └───────────┬───────────────┘        ┌────────────────────────┐     │
│              │ ses/UDP                │ QML panel (voice-qml)  │     │
│              ▼                        │ CreateDataView + Xp.*  │     │
│  ┌───────────────────────────┐        └────────────────────────┘     │
│  │ Ses Bus Host (LAN, UDP)   │◄──── diğer simülatörler/istemciler    │
│  └───────────────────────────┘                                      │
└─────────────────────────────────────────────────────────────────────┘
        │
        ▼
  tools/voice-probe (test/izleme client'ı)
```

- **shared/voice** (statik kütüphane, X-Plane'siz ve test edilebilir): protokol, bus
  client, bus host, jitter buffer, mixer, cihaz yöneticisi, codec arayüzü. Depoda
  `shared/voice/` (emsali: `shared/primedata`).
- **audio/ (veya voice/)** top-level dizin → `prime-audio-plugin` (.xpl): motoru
  başlatan/durduran yaşam döngüsü, faultguard, dataref/cmd yayını, diag kodları,
  features.json bölümü (ya da kendi konfig dosyası — bkz. K6).
- **UI:** QML panel — ama nerede ve nasıl çalışacağı **K1**'de tartışılacak (prime-qml.dll
  double-load riski). UI state ve komutların QML'e taşınma yolu **K2**'de.
- **tools/voice-probe:** primedata-probe emsalinde console/Qt aracı; bus'a test
  client'ı olarak katılır, loopback ses testi, istatistik.

### 4.2 İletişim düzlemleri (öneri)

1. **Kontrol düzlemi** (düşük hızlı, güvenilir): katıl/ayrıl/bağla/kopar, participant
   listesi, roller, cihaz durumu. İki aday: (a) primedata registry + dataref köprüsü,
   (b) kendi protobuf protokolü (primedata Envelope kalıbıyla birebir uyumlu ama ayrı
   proto/port). → **K2**
2. **Ses düzlemi** (yüksek hızlı, kayba toleranslı): 10 ms PCM frame'leri, sıra no +
   timestamp + busId + senderId başlığı, UDP; kayıplar atlanır, jitter buffer ile
   oynatılır. Kontrol ile aynı socket ya da ayrı port → **K5**.

### 4.3 Ses zinciri (client tarafı, öneri)

```
mic → cihaz yakalama (device manager) → PTT/voice-aktivite gate → codec arayüzü
    → [MVP: passthrough PCM] → paketleyici (seq, ts, busId) → UDP send

UDP recv → sıra/timestamp → jitter buffer (adaptif) → codec çöz
    → bus mixer (bus başına gain/mute, kişi başı gain/mute) → efekt zinciri slotu (boş)
    → cihaz çalma (device manager)
```

- Audio thread gerçek zamanlıdır: kilit/alokasyon yok; SPSC ring buffer'larla network ve
  ana thread ile konuşur.
- Cihaz yöneticisi: enum + **hotplug bildirimi**; "yeni cihaz takıldı → current yap"
  politikası konfigüre edilebilir (her zaman geç / sadece tercih edilen ad eşleşirse /
  manuel). → **K4** (API seçimi: miniaudio vs WASAPI vs OpenAL).
- Bus host: katılımcı kaydı (join/leave/heartbeat), bus üyelik tablosu, paket yönlendirme
  (ya merkezi mix ya da mesh-forwarding), yetkili komutları (kick/move). Merkezi mix vs
  yönlendirme seçimi → **K7**.

### 4.4 Önerilen MVP kapsamı (MVP-1) ve sonrası fazlar

**MVP-1 (çekirdek, tek hedef: iki makine arasında net, düşük gecikmeli intercom):**

1. shared/voice motor kütüphanesi + unit testleri (jitter, mixer, framing, bus durum
   makinesi).
2. Bus host + bus client, LAN UDP; join/leave/heartbeat/timeout.
3. Cihaz yönetimi: enum, seçim, hotplug otomatik geçiş.
4. Yakalama → gönderim; alma → mix → çalma; PTT (komut bağlama) + always-on.
5. prime-audio plugini: yaşam döngüsü, faultguard + restart, diag kodları, dataref/komut
   yayını.
6. QML panel (self): cihaz seçimi, bus listesi katıl/ayrıl, kişi mute/gain, bağlantı
   durumu. Instructor işlemleri: katılımcı kopar/bağla (rol modeli → K8).
7. voice-probe (minimal): katıl, loopback, istatistik.
8. features.json (veya kendi konfig) bölümü, registry.txt / dataref köprüsü.

**Faz 2 (modüler efektler):** 3D pozisyonel ses (koltuk/dinleyici konumu, mesafe
zayıflaması), radyo DSP zinciri (band-limit, PTT click, statik/squelch, gürültü),
bus başına gain/EQ preset.

**Faz 3 (gerektiğinde):** Opus codec modülü (`IAudioCodec` arkasına), oturum kaydı
(debrief), WAN transport, instructor istasyonu tool'u.

---

## 5. Kritik Karar Noktaları (dış tarafla tartışılacak)

Bunlar brief'i hazırlayan tarafın tek başına kapatmadığı, dış tarafla görüşülerek karar
bağlanması istenen noktalardır. Her biri için seçenekler ve bir ön görüş listelenmiştir.

### K1 — Standalone plugin + QML panel: prime-qml.dll double-load sorunu (EN KRİTİK)

Kullanıcı **standalone plugin** istedi (T7). Ancak QML panel (T5) için prime-qml.dll
şart. Mevcut köprü plugin'in **kendi dizininden** yüklenir; ikinci bir plugin kendi
klasörüne prime-qml.dll + Qt DLL'lerini koyarsa, süreçte **iki ayrı Qt yüklemesi**
oluşur (aynı DLL adı, farklı yollar) — paylaşılan stateler ve GL context ile ciddi
kararsızlık riski. Seçenekler:

- **K1a (önerilen yön):** UI, prime-general tarafındaki mevcut QML altyapısıyla
  barındırılsın. Voice paneli, zaten var olan QML deployment'larından biri olarak
  (voice-qml/) prime-general'ın QML bridge'i üzerinden açılır; prime-audio'ya
  dataref/primedata üzerinden bağlanır. Standalone plugin UI'sız kalır (motor + ağ).
  Dezavantaj: UI, prime-general kurulu olmayı gerektirir (zaten kurulur).
- **K1b:** prime-qml.dll'i tek bir dizinden (örn. paylaşımlı bir klasörden) yükleyip iki
  pluginin de aynı module handle'ı paylaşması (GetProcAddress ile bulma / inter-plugin
  API). Hassas ama çözülebilir; köprü sürümleme (api v8) buna uygun görünüyor.
- **K1c:** Standalone plugin QML'i tamamen bırakır; UI'ı core/Window + elle çizim
  (basit liste/buton UI) veya native Win32 panelle yapar. En kötü UX/kalkınma maliyeti.
- **K1d:** prime-audio bir **feature** olarak general'a girer (standalone kararından
  geri dönüş). Supervisor, menü, management panel, QML host hepsi hazır gelir.
  Kullanıcının T7 tercihi bunu dışlıyor; ancak teknik olarak en az sürtünmeli yol.

> Tartışma: K1a kabul edilebilir mi, yoksa prime-audio'nun kendi Qt hostunu taşıması
> gerekir mi? (Ayrıca ikinci bir Qt yüklemenin gerçek riski — aynı süreci iki kez —
> pratikte test edilmeli.)

### K2 — Kontrol düzlemi ve structured state taşıma (string kısıtı)

UI/instructor işlemleri için: katılımcı listesi (isimler!), bus listesi, üyelik durumu,
cihaz listesi (isimler), yetki komutları. Kısıt: `DatarefPublisher` string tipi
**yayınlamıyor** (int/float/int dizi/writable float dizi var); primedata `StoredData`
ise string + int32 dizi taşıyabiliyor ama SimSource dataref bağlamasıyla sınırlı.
Seçenekler:

- **K2a (önerilen):** prime-audio kendi dataref'lerini yayınlar (int/float/diziler);
  registry.txt'e `voice.*` satırları eklenir; QML panel `Xp.voice.*` üzerinden okur/yazar.
  İsimli listeler (katılımcı adları, cihaz adları) için: sabit slot modeli (slot 0..N,
  her slotun id+state'i int değerler; adlar... ) ya da primedata tarafına **string/byte
  destekli değerler** eklenmesi (küçük bir SimSource extension'ı: dataref tabanlı
  `XPLM_TYPE_DATA` byte dizisi ↔ string değer).
- **K2b:** prime-audio kendi kontrol protokolünü kurar (primedata Envelope kalıbı,
  ayrı proto `voice.proto` + port). QML paneli bu protokole bağlamak için ya
  prime-qml.dll'e ikinci bir data servisi eklenir ya da QML panel yerine düz
  primedata değerlerine dayalı kısıtlı bir UI kalır.
- **K2c:** Hibrit: durum (statü, sayaçlar, seçimler) dataref/registry ile; nadir ve
  yapısal işlemler (kick, move, bus kurma) X-Plane komutları (`prime/voice/...`) veya
  primedata command registry satırları üzerinden.

> Tartışma: hangi düzlem kombinasyonu? String taşıma ihtiyacını nerede çözeceğiz
> (SimSource'a byte-array/string desteği mi, sabit slot modeli mi)?

### K3 — Bus host yerleşimi ve keşfi

- **K3a (önerilen MVP):** host prime-audio plugininin bir modu: konfigürasyonla
  "bu makine host" (öğretmen simülatörü). Diğerleri client. Basit, ek deployment yok.
- **K3b:** Ayrı konsol uygulaması `tools/voice-bus` (instructor PC'sinde çalışır,
  X-Plane'siz). Avantaj: simülatörden bağımsız yaşam. Deployment sorumluluğu ekler.
- **K3c:** Otomatik host seçimi/election (port probe / broadcast). Kurulum kolaylığı
  güzel ama karmaşıklık ve edge-case riski (iki host, host düşmesi, migration).
- Keşif: sabit konfig (host ip:port) vs broadcast/mDNS. MVP için sabit konfig + (isteğe
  bağlı) basit UDP announce yeterli olur.

### K4 — Ses cihazı API'si (hotplug gereksiniminin kalbi)

Gereksinim: cihaz enum + seçim + **yeni cihaz takıldığında otomatik current yapma**.
Seçenekler:

- **K4a (önerilen): miniaudio** (tek header, MIT, public domain): capture/playback birleşik,
  device enum + hotplug callback dahili, resampling dahili. Yeni üçüncü parti dosya
  (tek .c/.h) — kullanıcı dış kütüphaneye açık (T10). Hızlı geliştirme.
- **K4b:** Doğrudan **WASAPI** + `IMMNotificationClient`: tam kontrol, sıfır bağımlılık,
  ama daha fazla platform kodu (device switch sırasında stream restart, format pazarlığı,
  sample rate dönüşümü).
- **K4c:** **OpenAL** (SoundManager emsalı): çalma tarafı doğal; capture (alcCapture…) ve
  hotplug zayıf; X-Plane/OpenAL sürüm bağımlılığı. Önerilmez.

> Not: prime-general'ın SoundManager'ı (WIP) kendi ALC cihazını açar. Hangi API seçilirse
> seçilsin, iki ses altsisteminin (uyarı sesleri + voice) Windows shared-mode mixer'da
> birlikte çalışması doğrulanmalı.

### K5 — Protokol/transport detayları

- Tek socket (kontrol + ses, başlıkta tip) vs ayrı portlar (öneri: **ayrı** — ses
  paketlerinin kontrol işleme yolunu kirletmemesi için).
- Frame başlığı önerisi: magic, version, msgType, senderId, busId, seq, timestamp
  (fixed little-endian, protokol düzeyinde minimal — ses paketlerinde protobuf KULLANMA,
  per-paket overhead gereksiz). Kontrol mesajları için protobuf (voice.proto) ya da
  basit sabit struct — K2 ile bağlantılı.
- Jitter buffer: adaptif (40–120 ms), kayıp örtme (son frame tekrarı / silence), clock
  drift ( sender alıcı saat kayması) için per-sender resample/pad stratejisi.
- Sağlamlık: heartbeat + timeout + otomatik yeniden katılma (primedata Client kalıbı:
  hello/heartbeat 1 sn, timeout 3 sn); host yeniden başlarsa client'lar otomatik
  reconnect.
- Soket katmanı: boost::asio (repoda var) vs ham Winsock (UdpLink emsalı).

### K6 — Konfigürasyon ve kalıcılık

- **K6a (önerilen):** features.json'a `voice` bölümü (general konvansiyonuna uyum;
  plugin standalone olsa da dosya formatı/dizini aynı kalır). Pencere durumu
  `windows.json`, cihaz tercihleri `config/voice.json` (ayrı dosya da olabilir).
- **K6b:** prime-audio kendi konfig dosyasını yönetir (standalone bağımsızlık).
- Roll/oturum bilgisi (kim instructor?) nerede tutulur — K8 ile bağlantılı.

### K7 — Host yönlendirme modeli

- **K7a (önerilen): relay/fwd** — host paketleri bus üyelerine yönlendirir (mix yapmaz).
  Client kendi mix'ini yapar. Host hafif, gecikme düşük, katılımcı başına ölçek iyi.
- **K7b:** Merkezi mix — host bus başına tek akış gönderir; downlink bant genişliği
  sabit, ama kişi başı gain/mute kontrolü host tarafına taşınır (UI komutlar host'a
  gider), katılımcı özel mix mümkün değil.
- **K7c:** Full mesh (host yalnızca katalog) — 7-8 kişiye kadar sorun değil; N² akış,
  NAT yok LAN'da sorun değil ama yönetim (kick) host'ta bilgi gerektirir.
- LAN + 7-8 kişi için bant genişliği hiçbirini sınırlamaz; seçim yönetim modeliyle
  ilişkili.

### K8 — Rol/yetki modeli

- Kimlik: nickname + host atadığı participantId? Basit parola/token (instructor yetkisi)?
- Instructor yetkileri: kick/move/bus kur. Kendi kendine mi (yerel rol bayrağı) yoksa
  host doğrulamalı mı?
- Öneri MVP: features.json'da `role: instructor|pilot|observer` + host tarafında
  kick/move komutlarını sadece instructor id'lerine kabul etme. Basit ama sahte id
  riski LAN'da kabul edilebilir.

### K9 — PTT ve konuşma aktivitesi

- PTT: X-Plane komutu (`prime/voice/ptt`) + joystick/donanım bağlama (repoda io/panels
  girdi kalıpları var) + UI butonu. Voice-aktivite (VAD) MVP'de şart değil; modüler
  eklenebilir. Always-on (intercom) varsayılan.
- Kişi başı "kendi sesimi duy" (self-monitor/sidetone) gerekli mi? (Eğitimde genelde
  istenmez ama panelde seçenek olabilir.)

### K10 — Dizin ve isimlendirme

- Top-level dizin adı: `audio/` mu `voice/` mi? Plugin adı: `prime-audio-plugin`?
  İmza: `com.prime.audio`? QML deploy klasörü: `voice-qml/`? Diag kod aralığı (kullanılmayan
  yeni bir 1xxx/6xxx aralığı)? Portlar: ses düzlemi için boş bir port (örn. 49300,
  kontrol için 49301) — mevcut portlar 3.10'da listelendi.
- Bu isimlendirmeler repo konvansiyonlarına göre netleştirilecek.

---

## 6. Riskler ve Dikkat Noktaları

1. **Qt double-load (K1):** Aynı X-Plane sürecinde iki prime-qml.dll/Qt yüklemesi.
   Test edilmeden standalone + QML kombinasyonu kesinleşmemeli.
2. **Ses thread'i gerçek zaman disiplini:** audio callback içinde kilit/alokasyon/X-Plane
   çağrısı yok; ring buffer + lock-free. Aksi halde X-Plane sesinde ve sim'de
   düzensizlik olur.
3. **Ana thread disiplini:** X-Plane API'leri (dataref, komut, pencere) yalnız
   X-Plane/thread'inden; motor eventleri flight loop'ta poll edilmeli (primedata
   data feature'ının poll kalıbı gibi).
4. **Fault yönetimi:** Standalone pluginde FeatureManager supervisor'u yok; en azından
   faultguard + flight loop fault handler + basit restart/backoff politikası plugin
   içinde kurulmalı (core faultguard hazır; emsal: feature supervisor davranışı).
5. **Cihaz değişimi sırasında akış sürekliliği:** hotplug anında capture/playback
   stream'lerinin güvenli restart'ı; default cihazın işletim sistemi tarafından
   değişmesi durumu (policy: takip mi, sabit mi).
6. **İki ses altsistemi:** SoundManager (OpenAL, WIP) ile prime-audio'nun aynı makinede
   uyumu (shared mode mixing) doğrulanmalı.
7. **Firewall/izinler:** LAN bind `0.0.0.0` gerektiğinde Windows firewall istemi; kurulum
   dokümanı (primedata zaten aynı durumu yaşıyor).
8. **Paket kaybı çift yönlü ses bozulması:** kayıp örtme stratejisi (silence vs son frame
   tekrarı) ve jitter buffer büyüklüğü UX'i belirler; birim test + probe ile ölçülmeli.
9. **Dataref tip kısıtı (K2):** isimli listelerin taşınması; erken kararlaştırılmalı.
10. **Port/çakışma:** mevcut port haritası (3.10) gözetilmeli.

---

## 7. Dış Taraftan Beklentiler (Pazartesi geri dönüş için)

Dış tarafla tartışıp bir **nihai tasarım plan dokümanı** üretilecek; o dokümanda
aşağıdakilerin olması beklenir:

1. **K1–K10 maddelerine net kararlar** (gerekçeleriyle; gerekirse kullanıcıyla
   tartışılarak).
2. Modül/bileşen listesi + sorumlulukları + thread modelleri.
3. Protokol tanımı (mesaj setleri, wire format, portlar) — LAN MVP odaklı, ileriye
   taşınabilir.
4. prime-xplugin yerleşim planı: hangi dizin, hangi CMake hedefleri, hangi mevcut
   altyapıların (core, primedata, qml, diaglog, configpaths, features.json, primetool)
   nerede kullanılacağı.
5. MVP-1 iş kırılımı ve kabul kriterleri (iki makinede uçtan uca intercom, hotplug
   davranışı, fault/restart davranışı, gecikme bütçesi).
6. Faz 2/3 roadmap'i (modüler efektler, Opus, kayıt, WAN).
7. Test stratejisi: shared/voice unit testleri, voice-probe senaryoları, iki-PC entegrasyon
   testi.

**Pratik not:** Nihai plan prime-xplugin repo konvansiyonlarına (Bölüm 3) birebir
uyacak şekilde yazılmalı ki doğrudan dizin/dosya olarak repoya uyarlanabilsin.

---

*Bu brief, prime-xplugin deposunun uçtan uca incelenmesi ve kullanıcıyla yapılan
görüşmeler temel alınarak hazırlanmıştır. Bağlayıcı karar değildir; tartışma temelidir.*




