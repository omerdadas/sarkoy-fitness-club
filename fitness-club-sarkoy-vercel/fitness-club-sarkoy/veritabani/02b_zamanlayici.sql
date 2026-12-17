-- Rezervasyon süresi dolunca otomatik iptal (pg_cron). Ayrı dosyadır: pg_cron açılamazsa ana kurulum etkilenmez.
-- Çalışmazsa Supabase > Database > Extensions sayfasından pg_cron'u aç ve tekrar dene.
create extension if not exists pg_cron;
select cron.schedule('rezervasyon-sure-doldu', '*/15 * * * *', 'select public.expire_orders()');
