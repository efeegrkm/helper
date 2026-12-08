# PRIME Kod Yazma Standartları (prime-xplugin / prime-* projeleri)

> Kaynak: `C:\workspace\projects\prime-xplugin` kod tabanından (bizzat incelenerek) çıkarılmıştır.
> Amaç: Yeni **prime-audio** modülü ve diğer prime projeleri için, mevcut kod tabanıyla **birebir uyumlu** kod üretmek.
> Bu belgedeki her kural, gerçek dosyalardan alınmış örneklerle desteklenmiştir. Şüpheye düşüldüğünde
> yapılabilecek en iyi şey: ilgili modülde benzer bir dosya açıp ona bakmak.

---

## 1. Dil, araç ve platform temeli

| Konu | Tercih | Kaynak kanıtı |
|---|---|---|
| Dil standardı | **C++20** (`CMAKE_CXX_STANDARD 20`, `CMAKE_CXX_STANDARD_REQUIRED ON`) | `CMakeLists.txt:4-5` |
| Derleyici | MSVC (Visual Studio 2022, x64) — X-Plane 64-bit plugin | `CMakeLists.txt:21-42` |
| Qt | Qt 6.8.3 yalnızca Qt araçlarında ve `prime-qml.dll`'de; çekirdek plugin kodu **Qt kullanmaz** | `qml/CMakeLists.txt:1` |
| JSON | nlohmann/json (`<nlohmann/json.hpp>`) — feature ayarları için | `general/feature.h:9` |
| Ses | OpenAL (C API, `#include <al.h>`, `<alc.h>`) | `general/soundmanager.h:4-5` |
| XPLM SDK | `HVL_SIM_COTS_DIR` ortam değişkeninden (COTS) | `CMakeLists.txt:62` |
| Format aracı | Repo kökünde `.clang-format` yok; stil elle tutarlı tutuluyor. **Yeni kod mevcut stili birebir takip etmeli.** | — |

**prime-audio için not:** OpenAL zaten `SoundManager` içinde kullanılıyor (`general/soundmanager.h`). Yeni ses
modülü OpenAL'e devam etmeli; yeni bir ses kütüphanesi (FMOD, miniaudio vb.) ancak mentör kararıyla eklenir.

---

## 2. Dizin ve dosya organizasyonu

```
prime-xplugin/
├── core/            # plugin iskeleti: plugin, window, flightloop, faultguard, hangwatchdog
├── diaglog/         # yapılandırılmış log altyapısı (E-kodları, origin/level)
├── dataref/         # ayrı plugin: prime-dataref
├── general/         # prime-general plugin'inin kendisi
│   ├── features/    # HER FEATURE AYRI KLASÖR: cls, data, editor, glasscockpit, gns, io, map, ...
│   │   └── gns/     # gnsfeature.h/.cpp + feature'a özel yardımcılar (xplanesimio.h)
│   ├── aircraft/    # uçak modelleri: c172digital, b1900d, pa44digital, power...
│   ├── power/, cas/, calibration/, mfdbuttons/, sim/, qmlhost/
│   ├── soundmanager.h/.cpp   # mevcut ses yöneticisi (prime-audio'nun temel alacağı yer)
│   └── feature.h, featuremanager.h, jsonread.h, featurewindow.h, windowstate.h ...
├── shared/          # plugin bağımsız, saf C++ kütüphaneler (X-Plane'e değil mantığa ait kod)
│   ├── geo/ gns/ map/ navdata/ terrain/ primedata/ hardware/ spatial/ editor/ ui/
│   └── <modul>/tests/   # testler modülün yanında ayrı klasörde
├── gns-qt/          # Qt Quick view/model bileşenleri (plugin dışı, qml bridge'in kullandığı)
├── qml/             # prime-qml.dll (Qt Quick köprüsü) + qml-demo, gns-qml, glasscockpit-qml kaynakları
├── tools/           # bağımsız Qt uygulamaları: prime-calibrator, prime-gns, qml-viewer, io-simulator...
├── cmake/           # buildinfo.cmake, protobuf.cmake, casmessages.cmake ...
└── buildinfo.cmake
```

### Dosya isimlendirme

- **Tümü küçük harf**, kelime ayrımı **olmadan** bitişik yazılır: `gnsfeature.h`, `mapfeature.cpp`,
  `windowstate.cpp`, `udplink.h`, `qmlbridgeservice.h`.
- Çok kelimeli bileşikler bitişik yazılır (alt tire YOK): `flightloop`, `hangwatchdog`, `soundmanager`,
  `managementpanel`, `qmlbridgeservice`, `windowstate`, `airportdetaillayer`.
- Bir feature'ın ana dosyaları `<ad>feature.h/.cpp` (örn. `gnsfeature.h`). Yardımcı sınıflar kendi adlarını
  taşır (`xplanesimio.h`, `windowstate.h`).
- Her `.h` için `.cpp` eşleşir; yalnızca header-only yardımcılar (`jsonread.h`, `featurewindow.h`,
  `calibrationkeys.h`, `simio.h`) tek `.h` olarak yaşar ve `inline` fonksiyonlar içerir.
- Alt bileşenler klasör altına gider: `shared/gns/nav/`, `shared/gns/unit/`, `shared/map/layers/`,
  `shared/map/render/`, `general/features/io/systems/`.
- Büyük bir sınıf mantıksal parçalara bölünürse dosya adı sınıfın parçasına göre adlandırılır:
  `gnsnavigatoroperations.cpp`, `gnsnavigatorpersistence.cpp`, `gnsnavigatornearest.cpp` (hepsi aynı
  `GnsNavigator` sınıfının parçalarını taşır).

---

## 3. İsimlendirme (en kritik bölüm)

Kod tabanının **tutarlı Ungar benzeri önek sistemi** vardır. Bunu birebir uygula:

| Önek | Anlam | Örnek |
|---|---|---|
| `p` + PascalCase | Fonksiyon parametresi | `pPlugin`, `pSettings`, `pElapsedSeconds`, `pDistanceNm` |
| `m` + PascalCase | Üye değişken | `mPlugin`, `mIsPowered`, `mSettings`, `mNavigator` |
| `t` + camelCase | Yerel değişken | `tValue`, `tNumber`, `tItems`, `tPoppedOut`, `tWhat` |
| `k` + PascalCase | Sabit (`constexpr`) | `kEarthRadiusNm`, `kDisplayMarginSides`, `kPi`, `kDistanceTolerance` |
| `e` + PascalCase | `enum class` değeri | `ePilot`, `eCopilot`, `eException`, `eCallback`, `eDebug`, `eInfo` |
| `s` + camelCase | Dosya statik / static durum | `sFailureCount` (testlerde) |

- **Sınıf / struct / enum adları:** PascalCase → `GnsFeature`, `SoundManager`, `WavData`, `FeatureMenuItem`,
  `WindowSettings`, `LatLon`, `FaultInfo`.
- **Arayüzler:** `I` öneki → `IFeature`, `ISimSource` (interface'i belirten tek önek).
- **Fonksiyonlar:** camelCase → `getName()`, `onStart()`, `readScreenMargins()`, `distanceNm()`,
  `windowLimits()`.
- **Bool fonksiyon/değişkenler:** `is` / `has` / `codesAre` tarzı okunur cümle → `isUnitPowered()`,
  `isGpsAvailable()`, `isPlaying()`, `hasHigherPriority()`, `codesAreUnique()`, `failed()`.
- **Okuma/yazma fonksiyonları:** `readX` / `writeX` / `loadX` / `saveX` → `readWindowSettings()`,
  `readString()`, `loadWavFile()`, `makeScreenshotFolder()`.
- **enum class değerleri:** `e` öneki, PascalCase devam → `GnsSide::ePilot`, `FaultKind::eAccessViolation`,
  `Level::eWarning`, `Origin::eRemoteApp`, `AuralMessage::TcasTrafficAdvisory` *(istisna: soundmanager'daki
  enum değerleri e'siz; yeni kod e- öneki standardına uymalı)*.
- **enum değer sıralaması:** kritik öncelikli değerlere açık sayı verilir (araya koymak için boşluk bırak):
  `AuralMessage` içinde `None = 0`, sonra 10'ar/5'er artan değerler → yeni ses mesajı eklerken aradaki
  boş bir sayıyı kullan.
- **struct üyeleri:** daima `m` öneki + tanım yerinde varsayılan değer → `bool mVisible = false;`
  `int mWidth = 600;` (`featurewindow.h:16-22`).
- **constexpr sabitler** sınıf içinde de tanımlanabilir: `static constexpr int kDisplayMarginSides = 10;`
  (`gnsfeature.h:31`).
- **Namespace:** tamamen küçük harf, tek `prime` kökü ve modül alt-uzayları → `prime::geo`, `prime::gns`,
  `prime::power`, `prime::hardware`, `prime::diag`, `prime::map`, `prime::detail` (iç ayrıntılar için).
- **Include guard:** `#pragma once` **kullanılmaz**; klasör yolunu içeren guard kullanılır:
  ```cpp
  #ifndef PRIME_XPLUGIN_GENERAL_FEATURES_GNS_GNSFEATURE_H
  #define PRIME_XPLUGIN_GENERAL_FEATURES_GNS_GNSFEATURE_H
  ...
  #endif
  ```
  (diaglog kendi dünyasında `PRIME_DIAGLOG_ERRORCODES_H` kullanır.)
- **CMake değişken/opsiyonları:** `PRIME_XPLUGIN_*` (repo kapsamı) → `PRIME_XPLUGIN_BUILD_TESTS`,
  `PRIME_XPLUGIN_BUILD_QML`, `PRIME_XPLUGIN_XPLANE_DIRECTORY`, `PRIME_XPLUGIN_STRICT`.

### İsimlendirme örnekleri (birebir kopya)

```cpp
// Üye hizalaması: aynı bloktaki üyeler eşitlenir (gnsfeature.h:100-110)
Plugin*                            mPlugin   = nullptr;
Aircraft*                          mAircraft = nullptr;
power::PowerModel                  mDefaultPower;
Settings                           mSettings;
FlightLoop                         mLoop;
std::unique_ptr<gns::GnsNavigator> mNavigator;

// Init listesi: virgül yeni satırda, hizalı (jsonread.h:23-28)
JsonReader(const nlohmann::json& pObject, std::string pPrefix, WarnFunction pWarn)
    : mObject(pObject)
    , mPrefix(std::move(pPrefix))
    , mWarn(std::move(pWarn))
{
}
```

- `const std::string&` parametreler yaygın; `std::string` **değerle** alınır ve init listesinde
  `std::move` edilir (`GnsFeature(std::string pName, std::string pDefaultDevice, GnsSide pSide)`).
- Üye olarak ömrü boyunca değişmeyen dizgiler `const std::string mName;` şeklinde const tutulur
  (`gnsfeature.h:91-98`).

---

## 4. Kod stili

- **Allman süslü parantez:** her blok açılışı yeni satırda. Fonksiyon, sınıf, if, for — hepsi.
  *(İstisna: `soundmanager.h` bazı yerlerde aynı-satır açar — bu eski bir dosyadır, örnek alınmamalı.
  Yeni kodda Allman.)*
- Girinti: **4 boşluk**, sekme yok.
- Satır uzunluğu ~120 karaktere kadar esner ama okunabilirlik hizalaması korunur.
- **Boş satır disiplini:** parantez açıldıktan/öncesinde ve anlamlı bloklar arasında boş satır bırakılır;
  tek satırlık if gövdesi bile süslü parantezlidir.
- **Yorumlar:** Kod tabanında iki yorum dili var:
  - **Header/inline açıklamaları: ASCII Türkçe** (Türkçe karakter kullanılmaz: "çağrılır" değil
    `cagrilir`): `// features.json'daki features.<ad> nesnesi; enable'dan once her seferinde cagrilir.`
    (`feature.h:55`), `// Yalniz X-Plane thread'inden.` (`feature.h:73`)
  - **Log mesajları: İngilizce** (aşağıda, §7).
  - Yorumlar "ne"yi değil **"neden"i** anlatır; davranış sözleşmesi yazar: "nullptr geldikten sonra
    pointer tutulmaz." (`feature.h:58`)
- `catch (...)` boş bloklar yalnızca fault raporlama sınırlarında (`feature.h:83`); istisna asla callback
  sınırından dışarı kaçmaz (§6).
- Modern C++: `std::make_unique`, `if constexpr`, `enum class`, `std::string_view`, `std::filesystem::path`,
  tanım yerinde `using` (`using FaultReporter = std::function<...>;`).
- Üçüncü parti header'lar kendi başlıklarından **ayrı bir blokta**, önce std, sonra üçüncü parti, sonra
  proje başlıkları sıralanır:

```cpp
#include <algorithm>          // std
#include <string>

#include <nlohmann/json.hpp>  // 3rd party
#include <XPLMUtilities.h>

#include "faultguard.h"       // proje
#include "jsonread.h"
```

---

## 5. Mimari: Feature tabanlı plugin yapısı

### 5.1 İki plugin, ortak çekirdek

- **prime-dataref** (`dataref/`) ve **prime-general** (`general/`) ayrı X-Plane plugin'leridir; ikisi de
  `core/`'daki çekirdeği paylaşır. Plugin çıkışı `win.xpl` (X-Plane zorunluluğu).
- Yeniden kullanılabilir mantık `shared/` altında **X-Plane'den bağımsız saf kütüphane** olarak yazılır;
  `general/` onları X-Plane'e bağlar. `shared/geo/geo.h` gibi modüller tek bir XPLM başlığı bile içermez.

### 5.2 Feature deseni (prime-audio'nun izleyeceği desen)

Yeni bir özellik = yeni bir **Feature**. `general/features/<ad>/<ad>feature.h/.cpp` + `IFeature` arayüzü:

```cpp
class IFeature
{
public:
    virtual const std::string& getName() const = 0;
    virtual bool onStart(Plugin* pPlugin) = 0;     // plugin yüklendiğinde
    virtual void onStop() = 0;                     // plugin kapanırken
    virtual void onEnable() = 0;                   // features.json 'enabled: true'
    virtual void onDisable() = 0;                  // kapatılınca; kaynakları bırak
    virtual void onConfigure(const nlohmann::json&) {}   // her enable'dan ÖNCE çağrılır
    virtual void onAircraftChanged(Aircraft*) {}   // nullptr geldikten sonra pointer TUTULMAZ
    virtual void onEmergencyStop() noexcept {}     // hata anında güvenli duruma geç
    virtual std::vector<FeatureMenuItem> getMenuItems() { return {}; }
};
```

(`general/feature.h`). Kayıt, `generalplugin.cpp` içinde fabrika lambda'sıyla yapılır:

```cpp
mFeatureManager.registerFeature(FeatureDescriptor{
    []() { return std::make_unique<GnsFeature>("gns", "gns1", GnsSide::ePilot); } });
```

**prime-audio için beklenen şekil:** `general/features/audio/audiofeature.h/.cpp`
(`AudioFeature : public IFeature`, `getName()` → `"audio"`), `generalplugin.cpp`'ye
`mFeatureManager.registerFeature(FeatureDescriptor{ []() { return std::make_unique<AudioFeature>(); } });`
ile kayıt, `features.json`'a `"audio": { "enabled": true, ... }` bölümü.

### 5.3 Yaşam döngüsü kuralları

- `onStart` plugin'i bağlar (`mPlugin = pPlugin`), menüyü kurar, komutları kaydeder.
- `onConfigure` **her enable'dan önce** çağrılır → `JsonReader` ile okunur (§5.4). Enable/disable döngüsü
  ayar değişikliğini almanın normal yoludur (features.json yeniden okunur).
- `onDisable` her kaynağı bırakmalı: thread, pencere, serial port, OpenAL source/buffer.
- `onEmergencyStop() noexcept` — hata anında nesne yok edilmez; sadece loop'lar, thread'ler ve sim'e
  yazımlar güvenli duruma alınır.
- Frame işi `FlightLoop` ile yapılır: `void tick(float pElapsedSeconds)` (`gnsfeature.h:68`).
- 15 saniyeden uzun kare kilidi `HangWatchdog`'u tetikler → uzun işler arka planda
  (`backgroundworker.h` deseni), callback'ler hafif olmalı.

### 5.4 Yapılandırma: features.json + JsonReader

- Ayar dosyası: `%LOCALAPPDATA%/prime/config/features.json`. Her feature kendi `features.<ad>` nesnesini
  `onConfigure` ile alır.
- Okuma daima **`JsonReader`** üzerinden: tip/aralık kontrollü, eksik anahtar sessizce default kalır,
  yanlış tip/ değer tek satır İngilizce uyarı üretir ve **hedef değişmez**:

```cpp
// featurewindow.h — features.json'daki window bölümü için birebir örnek
pReader.readBool("visible", pSettings.mVisible);
pReader.readBool("always_on_top", pSettings.mAlwaysOnTop);
pReader.readInt("width", pLimits.mMinimumWidth, pLimits.mMaximumWidth, pSettings.mWidth);
```

- JSON anahtar adları `snake_case` (`always_on_top`, `log_details`, `enabled`); kod tarafı bu anahtarları
  `const char* pKey` ile okur.
- Ayar struct'ı feature içinde `struct Settings { ... };` olarak toplanır, üyelerine default verilir
  (`gnsfeature.h:54-63`).

### 5.5 Pencereler ve kalıcılık

- X-Plane pencereleri `core/window.h` (`Window` sınıfı) üzerinden açılır; feature window şablonları
  `general/featurewindow.h`'de toplu helper'lardır (`WindowSettings`, `windowMenuItems`,
  `setWindowAlwaysOnTop`).
- Pencere durumu `%LOCALAPPDATA%/prime/state/windows.json`'a kaydedilir/restored edilir (`windowstate.h`);
  feature penceresi "son durumunu hatırlar" ve uçuş yüklenince gösterilir.
- Menü öğeleri `FeatureMenuItem{ ad, action, checked }` üçlüsüyle döner; `checked` closure döndürür
  (`featurewindow.h:53-70`).

### 5.6 Komutlar ve paylaşılan servisler

- X-Plane komut adları `prime/<alan>/<nesne>/<eylem>` → `prime/gns/gns1/toggle`,
  `prime/mfd/<display>/button_<n>` (log çıktılarında görüldü). Feature kendi komut adlarını
  `const std::string mToggleCommandName;` gibi const üyelerde tutar.
- Feature'lar arası paylaşılan alt sistemler `general/shared*.h/.cpp` (`sharedmap`, `sharednavdata`,
  `sharedterrain`, `sharedpanels`) ile tekilleştirilir; hardware soyutlamaları `shared/hardware/`
  (`realsimgear`, `serialport`, `panelservice`, `mfdbezel`).

---

## 6. Hata ve güvenlik politikası

1. **İstisna plugin sınırını asla aşmaz.** Feature callback'leri `runGuarded()` (SEH + try/catch sarmalı,
   `core/faultguard.h`) ile çağrılır; sonuç `FaultInfo{ mKind, mWhat }` olarak raporlanır.
2. Feature içinde hata olduğunda `reportFault(FeatureFault{...})` çağrılır; FeatureManager `onEmergencyStop`
   tetikler — nesne yaşar, işlemler durur. Hata log'u `reportCallbackFault(const std::string& pWhere, const
   FaultInfo& pFault)` deseniyle verilir (`gnsfeature.h:89`).
3. `noexcept` yalnızca gerçekten fırlatmayan fonksiyonlarda ve fault yollarında kullanılır.
4. Kaynak edinimi: thread'ler/loop'lar feature üyeleri olarak `FlightLoop` içinde; tekrar eden başlatma
   `manual restart succeeded` log'uyla idempotent yazılır.
5. Her pEncere/loop callback'i **yalnızca X-Plane thread'inden** çalışır; arka plan işi için
   `shared/gns/nav/backgroundworker.h` deseni kullanılır.

---

## 7. Log ve hata kodları

- **Log dili İngilizce, tam cümle, küçük harfle başlar, feature öneklidir:**
  `gns: powered on, the unit starts from the power up pages.`
  `navdata: database ready from the snapshot: 36241 airports, ...`
  `map: FMS flight plan 1 waypoint(s), LTAC .. LTAC, active LTAC.`
- Log formatı: `component: <durum>, <açıklama/neden>.` — ne olduğunu VE ne olacağını/nedenini söyler.
  Uyarılar çözüm ipucu verir: `io: calibration file not found: ... Run prime-calibrator.`
- API: `Plugin::writeLog / writeWarning / writeError`; log öneki feature adıdır (`mLogPrefix`).
- **diaglog** (`diaglog/`): yapılandırılmış satır — `zaman | thread | level | component | E-kod | origin |
  event | details | hint`. Kural: aynı mesaj 60 sn'de bir kez, sn'de 20 / dk'da 200 satır üstü düşer (E9010).
- **Hata kodları X-macro ile tanımlanır** (`general/generalcodes.h`):

```cpp
#define PRIME_GENERAL_CODES(X)
    X(3103, kRemotePortClosed, eRemoteApp, eError, "remote_port_closed",
      "The PLC host is up but nothing listens on remote_port: TwinCAT in Config mode or the task stopped?")
```

  Kod aralıkları bileşkiye ayrılır (general: 2xxx/3xxx). prime-audio kendi kod dosyasını
  (`PRIME_AUDIO_CODES(X)`) bu desende, kod bloklarını diğer bileşenlerle çakışmayacak aralıkta kurmalı
  (mentörle kod aralığı kararı alın).
- Sık tekrarlayan değerler tek kez loglanır: `mReportedMissing` (`soundmanager.h:156`) — "reported to the
  log only once".

---

## 8. Testler

- Çerçeve yok; elle yazılmış `main()` testleri. Konum: modül yanında `tests/` klasörü
  (`shared/geo/tests/geotests.cpp`, `shared/gns/tests/navtests.cpp`, `general/cas/tests/castests.cpp`).
- Helper deseni: `expectNear`, `expectTrue` benzeri; dosya-static `sFailureCount`; sabitler `k` önekli
  (`kDistanceTolerance`).
- Test adı `testXxx()` fonksiyonları; her davranış için okunur ad: `"distance antimeridian"`.
- Derleme: repo kök opsiyonu `PRIME_XPLUGIN_BUILD_TESTS` (varsayılan **OFF**), her modül CMake'i:
  `if(PRIME_XPLUGIN_BUILD_TESTS) add_subdirectory(tests) endif()`.
- Test edilebilirlik mimarisi: sim bağımlılıkları arayüz arkasında (`shared/primedata/simsource.h`,
  `shared/gns/nav/simio.h`) — ses modülünde dosya/decode katmanını da bu biçimde ayır.

---

## 9. CMake kuralları

```cmake
# shared/geo/CMakeLists.txt — modül CMake'inin tam kalıbı
set(PROJECT_NAME prime-geo)

add_library(${PROJECT_NAME} STATIC
    geo.h
    geo.cpp
)

target_include_directories(${PROJECT_NAME} PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/..
)

if(PRIME_XPLUGIN_BUILD_TESTS)
    add_subdirectory(tests)
endif()
```

- Hedef adları `prime-` öneki + modül: `prime-geo`, `prime-xplugin-core`, `prime-primedata-qt`,
  `prime-gns-qt`, `prime-qml`.
- Üst CMake: `project(prime-xplugin ...)`, C++20, MSVC uyarı paketleri opsiyonla:
  `PRIME_XPLUGIN_STRICT` (`/W4 /WX`), `PRIME_XPLUGIN_HARDEN` (`/sdl /guard:cf`), `PRIME_XPLUGIN_ASAN`,
  `PRIME_XPLUGIN_ANALYZE`. Yeni modül bu paketleri kendi içinde kapatmalı.
- Plugin hedefi için hazır fonksiyon: `prime_add_xplugin(<ad> SOURCES ...)` — çıktı `win.xpl`,
  `xplane-plugins/<ad>/64/` altına yerleşir ve `PRIME_XPLUGIN_XPLANE_DIRECTORY` tanımlıysa X-Plane'e
  otomatik kopyalanır (`CMakeLists.txt:67-101`).
- XPLM kütüphanesi COTS'tan: `$ENV{HVL_SIM_COTS_DIR}/XPLM` → `XPLM_64.lib` (`CMakeLists.txt:62,86`).
- Ortam şartı: Windows dışı platformda `message(FATAL_ERROR "Undefined platform.")` (`CMakeLists.txt:64`).
- `include_directories` yerine daima `target_include_directories` / `target_link_libraries`.
- Otomatik deploy adımları `POST_BUILD` custom command'larla; QML dosya kopyaları stamp dosyasıyla
  (`qml/CMakeLists.txt:77-89`) — yalnızca kaynak değişince çalışır.

### prime-audio için önerilen yerleşim

```
general/features/audio/audiofeature.h/.cpp   # AudioFeature : IFeature, features.json 'audio'
general/soundmanager.h/.cpp                  # mevcut; genişletilecek (bak §1)
shared/audio/...                             # plugin bağımsız ses mantığı varsa (codec, karıştırma)
shared/audio/tests/audiotests.cpp            # WAV ayrıştırma vb. testleri
```

`AudioFeature` şunları uygulamalı: `onStart` (SoundManager init + komut kaydı), `onConfigure`
(JsonReader ile ses klasörü/gain/kanal ayarları), `onEnable/onDisable` (çalma durumu), `onAircraftChanged`
(ucak modeline göre ses seti), `onEmergencyStop` (`stopAll()`), `getMenuItems` (panel göster/gizle).

---

## 10. Bilinen stil istisnaları (yeni koda taşınmamalı)

1. `general/soundmanager.h` — eski dosya: enum değerlerinde `e` öneki yok, bazı struct üyelerinde `m`
   öneki yok (`data`, `sampleRate`), bazı bloklar aynı satırda açılıyor, kısa param adları (`val`, `p`).
   prime-audio bu dosyayla çalışacak ama **yeni kod dominant stili** (§3–§4) izlemeli; mevcut satırlara
   dokunurken dosyanın kendi iç tutarlılığı korunmalı.
2. `xmap/` klasörü — git'ten kaldırılmış eski vendor kütüphane kopyası; kural kaynağı değil.

---

## 11. Hız kontrol listesi (her yeni dosya için)

- [ ] Include guard `PRIME_XPLUGIN_<KLASÖR_YOLU>_H`, `#pragma once` yok
- [ ] `namespace prime` (+ gerekirse alt uzay), Allman parantez, 4 boşluk
- [ ] `p`/`m`/`t`/`k`/`e` önekleri tam; tip adları PascalCase, fonksiyonlar camelCase
- [ ] Struct üyelerinde yerinde varsayılan değer; const üyeler mümkünse `const`
- [ ] Yorumlar ASCII Türkçe (davranış sözleşmesi yazan türden)
- [ ] Feature ise: `IFeature` + lifecycle metotları + `JsonReader` ile `onConfigure`
- [ ] Ayar anahtarları `snake_case`; aralık kontrollü `readInt/readBool/readString`
- [ ] Log mesajları: `feature: İngilizce cümle.` — ne olduğunu + ne olacağını söylüyor
- [ ] Yeni kalıcı hata koşulu varsa X-macro kodu (çakışmayan kod aralığı) tanımlı
- [ ] İstisna callback sınırını aşmıyor; `onEmergencyStop` güvenli durumu tanımlı
- [ ] X-Plane bağımsız mantık `shared/`'a, X-Plane bağımlı kabuk `general/features/<ad>/`'de
- [ ] Test edilebilir parçalar `tests/` klasöründe, `PRIME_XPLUGIN_BUILD_TESTS` ile derleniyor
- [ ] CMake: `prime-` önekli hedef, `target_*` komutları, test opsiyonu bağlantısı
