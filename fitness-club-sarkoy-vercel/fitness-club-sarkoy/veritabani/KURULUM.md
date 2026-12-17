# Veritabanı, e-posta ve bildirim kurulumu

Mimari: **Tarayıcı (index.html) → Supabase REST API → PostgreSQL.** Yeni randevu veya rezervasyon olunca veritabanındaki **trigger**lar sahibine Telegram bildirimi ve e-posta gönderir; müşteri e-posta yazdıysa ona da onay e-postası gider.

## Kurulum (yaklaşık 30 dakika)
1. supabase.com'da hesap aç > **New project**.
2. **SQL Editor**'de sırayla `01_sema.sql` ve `02_ornek_veri.sql` dosyalarını çalıştır. (Eski bir sürümü çalıştırdıysan önce `00_sifirla.sql`.) Hata alırsan hata metnini not et.
3. **Telegram botu:** Telegram'da `@BotFather` > `/newbot` > **token**'ı kopyala. Telefonda botu aç, "merhaba" yaz. Tarayıcıda `https://api.telegram.org/bot<TOKEN>/getUpdates` adresini aç; `"chat":{"id":123456789` sayısı **chat id**'dir.
4. **E-posta (Resend):** resend.com'da hesap aç > API Keys > anahtar oluştur.
5. Anahtarları SQL Editor'de kaydet (kendi değerlerinle):
```sql
insert into private.secrets values
 ('telegram_token','<TOKEN>'), ('telegram_chat_ids','<CHAT_ID>'),
 ('mail_api_key','<RESEND ANAHTARI>'),
 ('mail_from','Fitness Club Şarköy <onboarding@resend.dev>'),
 ('mail_owner','<SAHİBİN E-POSTASI>');
```
   Birden fazla alıcı için virgül kullan (`'111,222'`). **Not:** `onboarding@resend.dev` ile yalnızca Resend hesabının kendi e-posta adresine gönderilebilir; yani sahip bildirimi için `mail_owner`'ı Resend hesabındaki e-posta yap. **Müşterilere onay e-postası** için Resend'de alan adını doğrula ve `mail_from`'u o alan adına çevir (örn. `Fitness Club Şarköy <randevu@alanadi.com>`). Ücretsiz planın günlük ve aylık gönderim sınırı vardır; güncel limitleri resend.com/pricing adresinden kontrol et.
6. **Yönetici hesabı:** Authentication > Users > **Add user** (e-posta ve şifre, "Auto Confirm User" işaretli). Sonra:
```sql
insert into admins(user_id) select id from auth.users where email = '<YÖNETİCİ E-POSTASI>';
```
7. **Project Settings > API** sayfasındaki **Project URL** ve **anon public** anahtarı `public/index.html` içinde `sb:{u:"",k:""}` alanına yapıştır. `service_role` anahtarını **asla** siteye koyma.
8. (Önerilir) `02b_zamanlayici.sql`: süresi dolan rezervasyonları her 15 dakikada otomatik iptal eder. Hata verirse Database > Extensions'tan `pg_cron`'u açıp tekrar çalıştır.
9. Dene: sitede randevu al (Telegram ve e-posta gelmeli), `siteadresi/yonetim` adresinden yönetici e-posta ve şifresiyle gir.

## Yönetici panele nasıl girer?
Sitede yönetim bağlantısı yoktur. Yönetici `https://siteadresi/yonetim` adresini açar ve 6. adımda oluşturduğun e-posta ve şifreyle girer. Yeni yönetici eklemek için aynı adımı tekrarla. Şifre unutulursa Supabase > Authentication > Users'tan yeni şifre belirlenir. Yönetici olmayan bir kullanıcı giriş yapsa bile hiçbir veri göremez.

## Ürün, kategori ve ayarlar (Table Editor)
- `categories`: kategori ekle/sil/sırala. `products`: ürün adı, açıklama, fiyat, `stock`, `category_id`, `image_url` (fotoğrafı Storage'a yükleyip herkese açık adresi yapıştır). Ürünü gizlemek için `active` = false.
- `plans`: üyelik fiyatları. `settings`: telefon (`ph`), WhatsApp (`wp`), Instagram (`ig`), adres (`ad`), çalışma saatleri (`wh`), randevu saatleri (`ho`, `hk`), kapalı gün (`cg`: 0 Pazar ... 6 Cumartesi), sepet (`ct`: true/false), **rezervasyon süresi gün (`rz`, varsayılan 3)**, uygulama bağlantıları (`ia`, `ga`), harita (`mp`), KVKK metni (`kv`).
- Rezervasyon: müşteri sepeti onaylayınca ürünler `rz` gün adına ayrılır (stok düşer). Teslim alınınca `orders.status` = **Teslim edildi** yapılır. Süre dolunca otomatik **İptal** olur ve stok geri gelir. Panelde "Rezervasyonlar" sekmesi son teslim tarihini gösterir.

## ER diyagramı (mermaid.live veya VS Code Markdown önizleme)
```mermaid
erDiagram
  CUSTOMERS ||--o{ APPOINTMENTS : alir
  PLANS ||--o{ APPOINTMENTS : icin
  CUSTOMERS ||--o{ ORDERS : verir
  ORDERS ||--|{ ORDER_ITEMS : icerir
  PRODUCTS ||--o{ ORDER_ITEMS : satilir
  CATEGORIES ||--o{ PRODUCTS : icerir
  CUSTOMERS { bigint id PK
    text full_name
    text phone UK
    text email }
  PLANS { smallint id PK
    text name
    smallint months UK
    numeric price }
  APPOINTMENTS { bigint id PK
    bigint customer_id FK
    smallint plan_id FK
    date appt_date
    time appt_time
    text status }
  CATEGORIES { smallint id PK
    text name UK }
  PRODUCTS { bigint id PK
    smallint category_id FK
    text name
    numeric price
    int stock }
  ORDERS { bigint id PK
    bigint customer_id FK
    text status
    numeric total
    timestamptz expires_at }
  ORDER_ITEMS { bigint order_id PK,FK
    bigint product_id PK,FK
    int quantity
    numeric unit_price }
```

## Ders notları
- **Normalizasyon:** 1NF (her sütun tek değer), 2NF (`order_items` bileşik anahtarında `quantity` ve `unit_price` anahtarın tamamına bağlı), 3NF (müşteri bilgisi `customers`'ta, paket `plans`'ta, kategori `categories`'te; tekrar edilmez). `unit_price` bilerek tekrar edilir: sipariş anındaki fiyat korunur.
- **Bütünlük:** PRIMARY/FOREIGN KEY, UNIQUE (aynı telefon tek müşteri), CHECK (fiyat ≥ 0, stok ≥ 0, durum listesi, e-posta biçimi), `on delete set null` (kategori silinince ürün kalır).
- **Transaction:** `create_order` içinde stok düşürme ve kayıt tek işlemdir; stok yetmezse hepsi geri alınır. Fiyat sunucuda hesaplanır.
- **Trigger:** `appointment_created` (bildirim + e-posta), `appointment_status_changed` (durum e-postası), `order_status_changed` (iptalde stok geri + e-posta). **Zamanlanmış iş:** `pg_cron` ile `expire_orders()`.
- **View:** `v_appointments`. **İndeks:** tarih/saat, kategori, rezervasyon süresi için.
- **Güvenlik:** RLS açık. Ziyaretçi (anon) tablolara yazamaz; yalnızca `create_appointment` ve `create_order` fonksiyonlarını çağırır. Müşteri, randevu ve rezervasyon verilerini yalnızca `admins` tablosundaki kullanıcılar okur. Aynı numaradan günde en fazla 5 randevu talebi alınır. Örnek sorgular: `03_sorgular.sql`.

## Sınırlar
- Ürün fotoğrafı ve kategoriler şimdilik Table Editor'den yönetilir (panelde ürün düzenleme arayüzü yoktur).
- Bot ve e-posta anahtarları `private.secrets` tablosunda durur ve API'ye kapalıdır. Büyük kullanımda Supabase Vault önerilir.
- Ücretsiz Supabase projeleri uzun süre kullanılmazsa duraklatılabilir; güncel koşulları kontrol et.
