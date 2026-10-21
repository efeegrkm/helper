X-Plane Harita Plugini: Neler Yapılabilir, Neler Yapılamaz
20 Oct 2026 · @Görkem
Amaç
X-Plane 11 içinde, Kaşif ve dış veri kaynakları olmadan, sadece X-Plane'in kendi verisi ve OpenGL ile etkileşimli bir harita yapılabilir. Sonuç: haritada görülen pist, navaid ve arazi simülatördekiyle birebir aynı olur, dış veriyle oluşan uyumsuzluklar ortadan kalkar.
Haritanın beklenen yetenekleri: pan ve zoom, rota çizimi, haritaya tıklayıp nokta ve bölge işaretleme, harita etrafında butonlarla yönetim.
X-Plane haritası nereden geliyor?
X-Plane'in haritası diskte duran hazır bir görüntü değildir. X-Plane onu her seferinde kendi yerel dosyalarından anlık olarak çizer. Bu yüzden kopyalanacak bir "harita.png" yoktur, ama aynı ham veri bize de açıktır.
• Sahne (zemin): DSF dosyaları (Distribution Scenery Format). Dünya 1°×1° karolara bölünür, her karo bir .dsf dosyasıdır. İçinde arazi yüksekliği, su, arazi türü, yollar bulunur. Konum: X-Plane 11/Global Scenery/. Simülatörün 3D dünyası da buradan oluşur.
• Havalimanları: apt.dat (pist, taksi yolu, apron). Mevcut parse motorumuz bunu zaten okuyor.
• Navigasyon: navaid, fix ve hava yolu dosyaları (earth_nav.dat, earth_fix.dat, earth_awy.dat). Güncel veri varsa Custom Data/ klasöründedir.
Yapılabilenler ve yapılamayanlar
X-Plane SDK'nın izin verdiği her şey yapılabilir; SDK'da olmayan bir kapı ise açılamaz.
İş
Durum
Nasıl / neden
X-Plane'in haritasına rota, ikon, yazı eklemek
Yapılabilir
XPLMMap katmanı; zemin, zoom, pan X-Plane'den gelir
Kendi harita penceremizi açmak
Yapılabilir
XPLMCreateWindowEx; X-Plane içinde, pop-out da olabilir
Tıklama, sürükleme, scroll, butonlar
Yapılabilir (kendi penceremizde)
Pencere fare callback'leri
Haritaya nokta ve bölge işaretlemek
Yapılabilir (kendi penceremizde)
Tıklama konumu → lat/lon dönüşümü bizim kodumuzda
Simülatörün navaid, fix, havalimanı verisini almak
Yapılabilir
XPLMNavigation API, dosya okumadan
Uçak konumu, yönü, irtifası
Yapılabilir
Dataref'ler, anlık
Pist ve taksi yolu geometrisi
Yapılabilir
Mevcut apt.dat parse motorumuz
X-Plane ile aynı zemini (su, arazi, yol) üretmek
Yapılabilir, en çok emek isteyen kısım
DSF dosyalarını okuyup kendimiz çizmek
X-Plane'in harita görüntüsünü kendi penceremize koymak
Yapılamaz
SDK harita çizim motorunu veya piksellerini vermiyor
X-Plane'in harita penceresinde tıklama yakalamak
Yapılamaz
XPLMMap katmanları fare girdisi almıyor
Uydu görüntüsü, detaylı yer isimleri
X-Plane verisinde yok
Harita havacılık + topografya karakterinde olur
İki yol ve öneri
Tıklama ve buton ihtiyacı olduğu için önerimiz kendi pencerede, X-Plane verisiyle çizilen harita.

A: X-Plane haritasına katman (XPLMMap)
B: Kendi pencere + X-Plane verisi
Zemin
X-Plane'in kendi çizimi, hazır
DSF'ten bizim ürettiğimiz, aynı kaynak
Tıklama, nokta/bölge işaretleme
Yok
Var
Butonlar, özel arayüz
Sınırlı (ayrı pencere gerekir)
Tam kontrol
Geliştirme eforu
Düşük
Orta-yüksek (zemin kısmı)
Simülatörle tutarlılık
Tam
Tam (aynı dosyalar)
A yolu hızlı bir demo için kullanılabilir. Asıl ürün için B yolu gerekli.
Kim ne yapıyor?
X-Plane SDK pencereyi ve veriyi verir, bizim kodumuz veriyi işler, OpenGL ekrana çizer.
• X-Plane SDK (XPLM... fonksiyonları): X-Plane'in resmi olarak izin verdiği yöntemler. Plugin simülatörle sadece bunlarla konuşur: pencere, menü, fare olayları, dataref, navigasyon sorgusu. SDK'da olmayan bir şey yapılamaz.
• OpenGL: Pencerenin içine çizim. X-Plane her karede bizim çizim fonksiyonumuzu çağırır, içinde OpenGL komutları kullanılır.
• Bizim kodumuz: apt.dat motoru (mevcut, yeniden yazılmayacak), lat/lon ↔ ekran dönüşümü, etkileşim mantığı ve DSF'ten zemin üreten araç.
DSF'ten harita zemini üretmek
Mümkün: DSF binary ve X-Plane 11'de 7z ile sıkıştırılmış olduğu için metin editöründe okunmaz, ama format Laminar tarafından açıkça belgelenmiş ve resmi dönüştürme aracı var.
DSF'yi okunur hale getirmek
• Dosya 7z ile başlıyorsa önce 7-Zip ile açılır; ham DSF XPLNEDSF ile başlar.
• Laminar'ın DSFTool aracı (XPTools paketi) DSF'yi metne çevirir: DSFTool --dsf2text +41+029.dsf istanbul.txt
• Metin çıktısında zemin için gereken her şey koordinatlarıyla bulunur:
Satır türü
İçerik
Haritada kullanımı
TERRAIN_DEF
Arazi türleri (su, şehir, orman, tarla)
Renk sınıflandırması
BEGIN_PATCH / PATCH_VERTEX
Arazi üçgenleri: lon, lat, yükseklik
Su/kara alanları, hillshade
NETWORK_DEF + zincirler
Yollar, demiryolları
Çizgi katmanı
POLYGON_DEF
Orman alanları, bina blokları
Alan katmanı
Üretim hattı (offline, bir kere çalışır)
1. Oku: prototipte DSFTool metin çıktısı Python ile; üründe XPTools kaynağındaki DSFLib (C++) ile doğrudan DSF.
2. Sınıflandır: her üçgen arazi türüne göre renklenir (su mavi, şehir gri, orman yeşil).
3. Rasterize et: üçgenler görüntüye boyanır, köşe yüksekliklerinden hillshade hesaplanır, yollar üstüne çizilir.
4. Karola: her zoom seviyesi için 256×256 PNG karolar (z/x/y düzeni).
5. Plugin'de kullan: plugin sadece PNG karoları texture olarak yükler; DSF'ye runtime'da dokunmaz.
Sadece ihtiyaç duyulan bölge işlenir (Türkiye yaklaşık 100 karo). Sahne güncellenirse araç yeniden çalıştırılır.
Fizibilite testi (yaklaşık 1 gün): İstanbul karosu (+41+029) DSFTool ile metne çevrilir, kısa bir Python + matplotlib scripti su ve kara üçgenlerini boyar. Kıyı şeridi ve Boğaz düzgün çıkarsa yaklaşım kanıtlanmış olur.
Yol haritası
İlk üç adım tek başına "Kaşif'siz, X-Plane verisiyle etkileşimli harita" demosu için yeterli; zemin en son gelir.
1. Boş pencere, pan/zoom, uçak ikonu (dataref'lerle)
2. XPLMNavigation ile havalimanı ve navaid çizimi
3. Butonlar, nokta ve bölge işaretleme, kayıt
4. Mevcut apt.dat motoruyla pist ve taksi yolu geometrisi
5. Hava yolları (earth_awy.dat)
6. DSF'ten zemin: ayrı bir araçla karolar üretilir, plugin bunları texture olarak çizer (İstanbul karosuyla fizibilite testi 1. adımla paralel yapılabilir)
Kazanılan: offline çalışma, lisans bağımlılığı yok, simülatörle birebir tutarlılık. Kaybedilen: uydu görüntüsü ve detaylı şehir/yer ismi verisi.