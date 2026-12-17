# Siteyi GitHub ve Vercel'de yayınlama

Site tamamen statiktir (derleme gerekmez). Yayınlanan dosyalar `public/` klasöründedir; `veritabani/` ve notlar sitede görünmez.

## 1) Veritabanını kur
`veritabani/KURULUM.md` adımlarını uygula; `public/index.html` içindeki `sb:{u:"",k:""}` alanını doldur. Doldurmazsan site çalışır ama randevu ve rezervasyonlar salona ulaşmaz.

## 2) GitHub'a yükle
GitHub'da boş bir depo aç (README ekleme), sonra klasörün içinde:
```
git init
git add .
git commit -m "Fitness Club Şarköy web sitesi"
git branch -M main
git remote add origin https://github.com/KULLANICI/fitness-club-sarkoy.git
git push -u origin main
```

## 3) Vercel'e bağla
vercel.com > Add New > Project > GitHub deponu seç > Framework Preset: **Other** > Root Directory proje kökü kalsın (`public` seçme); ayarlar `vercel.json` içinden gelir > Deploy. Her `git push` siteyi otomatik günceller. HTTPS otomatiktir.
(Alternatif: klasörde `npm i -g vercel`, sonra `vercel --prod`.)

## 4) Yayından sonra
1. `public/` içindeki `index.html`, `robots.txt` ve `sitemap.xml` içinde **ALANADI** yazan yerleri gerçek adresle değiştir, `git push` yap.
2. Yönetim: `https://adresin/yonetim` (sitede bağlantısı yoktur; yönetici e-postası ve şifresiyle girilir).
3. Test: randevu al (Telegram ve e-posta geldi mi?), ürün rezervasyonu yap, yönetime gir, telefonda aç.

## Notlar
- **Vercel Hobby (ücretsiz) plan ticari kullanıma kapalıdır;** okul projesi ve deneme için uygundur. Salonun gerçek ticari sitesi için Pro plan veya başka bir hosting gerekir (vercel.com/docs/limits/fair-use-guidelines).
- `vercel.json` güvenlik başlıklarını (CSP dahil) ayarlar. Yeni bir harici servis eklersen CSP satırına o adresi ekle.
- Alan adı: Vercel > Settings > Domains. `.com.tr` için belge istenmez.
