-- DİKKAT: tüm site verisini siler (randevular, müşteriler, ürünler...). Telegram/e-posta anahtarları (private.secrets) korunur.
-- Eski bir sürümü çalıştırdıysan önce bunu, sonra 01_sema.sql ve 02_ornek_veri.sql dosyalarını çalıştır.
drop view if exists public.v_appointments;
drop table if exists public.order_items, public.orders, public.appointments, public.products,
  public.categories, public.customers, public.plans, public.settings, public.admins cascade;
drop function if exists public.create_appointment(text,text,smallint,date,time,text);
drop function if exists public.create_appointment(text,text,smallint,date,time,text,text);
drop function if exists public.create_order(text,text,jsonb);
drop function if exists public.create_order(text,text,jsonb,text);
drop function if exists public.trg_notify_appointment(), public.trg_appointment_status(), public.trg_order_status(), public.expire_orders(), public.is_admin();
drop function if exists private.tg(text), private.mail(text,text,text), private.mail_owner(text,text), private.addr();
