# X-Plane Harita Plugini — Proje Notu

## Amaç
X-Plane 11 içinde, Kaşif / OSM / dış navdata kullanmadan, sadece X-Plane'in
kendi verisi + OpenGL ile harita işlerinin ne kadarının yapılabildiğini
araştırmak (AR-GE). Hedef: haritada görülen pist, navaid, arazi simülatördekiyle
birebir aynı olsun.

İstenen yetenekler: pan/zoom, rota çizimi, haritaya tıklayıp nokta ve bölge
işaretleme, harita etrafında butonlarla yönetim.

## Çalışma şekli (önemli)
- Kullanıcı X-Plane plugin geliştirmeye yeni başlıyor ve kodu ANLAYARAK
  ilerlemek istiyor.
- Her seferinde tek küçük adım: az kod, her satırın ne yaptığı açıklanmış.
- Büyük, hazır kod blokları verme. Bir adım derlenip X-Plane'de test
  edilmeden sonrakine geçme.
- Açıklamalar Türkçe.

## Sabitler
- Simülatör: X-Plane 11 (SDK 3.0.x, XPLM300/301), Windows, 64-bit.
- Harita ayrı bir uygulama değil, X-Plane içinde çalışacak.
- Plugin dili: C++, derleme: CMake + Visual Studio 2022.
- Ekipte hazır bir apt.dat parse motoru var; yeniden yazılmayacak.
- SDK yolu: `C:/dev/XPSDK303` (farklıysa CMakeLists.txt'deki XPSDK'yı değiştir).
- Kurulum yeri: `X-Plane 11/Resources/plugins/HaritaPlugin/64/win.xpl`.
- Kullanıcının X-Plane kurulum yolunu bilmiyoruz; gerekirse sor.

## Şimdiye kadar öğrenilenler
- X-Plane'in haritası diskte hazır bir görüntü değil; X-Plane onu kendi
  dosyalarından (DSF sahne + apt.dat + nav verisi) anlık çiziyor.
- SDK, harita görüntüsünü veya çizim motorunu başka pencereye vermiyor.
- XPLMMap API ile X-Plane'in KENDİ harita penceresine katman eklenebilir:
  zemin, zoom, pan, havalimanları, pistler, navaid/fix/havayolları, FMS rotası
  X-Plane'den hazır gelir. Biz üstüne OpenGL ile çizeriz.
- `XPLMMapProject` / `XPLMMapUnproject` lat/lon <-> harita koordinatı verir.
- XPLMMap katmanları fare tıklaması ALMAZ. Denenecek fikir: çizim callback'inde
  OpenGL matrisleri + `XPLMGetMouseLocationGlobal` ile imlecin lat/lon'unu
  hesaplamak; "tıklama" yerine bir klavye komutuyla nokta eklemek.
- Bu yetmezse plan B: kendi pencere (`XPLMCreateWindowEx`) + zemini DSF'ten
  offline üretmek (DSFTool / DSFLib). Şimdilik bu yola girilmiyor.
- XP11 haritasının yaklaşma prosedürlerini kendiliğinden çizip çizmediği
  bilinmiyor; testte bakılacak.

## Durum
- Adım 1 kodu yazıldı (`src/plugin.cpp`, `CMakeLists.txt`):
  plugin yüklenir, Log.txt'ye yazar, Plugins menüsüne
  "Harita Plugin > Haritayi Ac" ekler, tıklanınca `sim/map/show_current`
  komutuyla X-Plane haritasını açar.
- Henüz gerçek SDK ile derlenmedi ve X-Plane'de test edilmedi.

## Adım planı (XPLMMap ile keşif)
1. [ ] Adım 1'i derle, kur, X-Plane'de menüden haritayı aç, Log.txt'yi kontrol et
2. [ ] Haritaya kendi katmanımızı ekle (`XPLMRegisterMapCreationHook`,
       `XPLMCreateMapLayer`), katman menüsünde görünsün
3. [ ] Katmana sabit bir çizgi çiz (ör. LTFM -> LTAC), zoom/pan'de yerinde kalsın
4. [ ] Uçağın konumunu dataref'ten okuyup izini çiz
5. [ ] Etiket ve ikon çizimi (`XPLMDrawMapLabel`, `XPLMDrawMapIconFromSheet`)
6. [ ] İmlecin lat/lon'unu hesaplama denemesi + tuşla nokta ekleme
7. [ ] 3+ noktadan bölge çizimi
8. [ ] Bulguları rapora işle: XPLMMap ile ne oldu, ne olmadı; plan B gerekli mi

## İlgili
- Ekip raporu (Claude Docs): "X-Plane Harita Plugini: Neler Yapılabilir,
  Neler Yapılamaz"
