-- Fitness Club Şarköy | İlişkisel veritabanı (PostgreSQL 15+, Supabase)
-- Sıra: 01_sema.sql -> 02_ornek_veri.sql -> 02b_zamanlayici.sql (isteğe bağlı)
create schema if not exists private;
create extension if not exists pg_net;

-- ===== TABLOLAR =====
create table public.plans (                        -- üyelik paketleri
  id     smallint generated always as identity primary key,
  name   text not null unique,
  months smallint not null unique check (months > 0),
  price  numeric(10,2) not null check (price >= 0),
  active boolean not null default true);

create table public.categories (                   -- ürün kategorileri (kategori 1-N ürün)
  id   smallint generated always as identity primary key,
  name text not null unique check (char_length(name) between 2 and 60),
  sort integer not null default 0);

create table public.customers (                    -- aynı telefon tek kayıt
  id         bigint generated always as identity primary key,
  full_name  text not null check (char_length(full_name) between 3 and 100),
  phone      text not null unique check (phone ~ '^[0-9]{10,15}$'),
  email      text check (email is null or email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'),
  created_at timestamptz not null default now());

create table public.appointments (                 -- müşteri 1-N randevu, paket 1-N randevu
  id          bigint generated always as identity primary key,
  customer_id bigint   not null references public.customers(id) on delete cascade,
  plan_id     smallint not null references public.plans(id),
  appt_date   date not null,
  appt_time   time not null,
  note        text check (char_length(note) <= 300),
  status      text not null default 'Bekliyor' check (status in ('Bekliyor','Onaylandı','İptal')),
  created_at  timestamptz not null default now(),
  unique (customer_id, appt_date, appt_time));
create index appt_day_idx on public.appointments (appt_date, appt_time);

create table public.products (
  id          bigint generated always as identity primary key,
  category_id smallint references public.categories(id) on delete set null,
  name        text not null check (char_length(name) between 1 and 100),
  description text,
  price       numeric(10,2) not null check (price >= 0),
  stock       integer check (stock >= 0),            -- NULL: stok takip edilmez
  image_url   text,
  image_fit   text not null default 'cover' check (image_fit in ('cover','contain')),
  sort        integer not null default 0,
  active      boolean not null default true);
create index products_cat_idx on public.products (category_id);

create table public.orders (                       -- rezervasyon: ürünler süre boyunca müşteri adına ayrılır
  id            bigint generated always as identity primary key,
  customer_id   bigint not null references public.customers(id) on delete cascade,
  status        text not null default 'Yeni' check (status in ('Yeni','Hazırlandı','Teslim edildi','İptal')),
  total         numeric(10,2) not null default 0 check (total >= 0),
  expires_at    timestamptz not null default now() + interval '3 days',
  cancel_reason text,
  created_at    timestamptz not null default now());
create index orders_exp_idx on public.orders (expires_at) where status in ('Yeni','Hazırlandı');

create table public.order_items (                  -- sipariş N-N ürün ilişkisini çözen ara tablo
  order_id   bigint  not null references public.orders(id) on delete cascade,
  product_id bigint  not null references public.products(id),
  quantity   integer not null check (quantity between 1 and 50),
  unit_price numeric(10,2) not null check (unit_price >= 0),   -- sipariş anındaki fiyat
  primary key (order_id, product_id));
create index order_items_product_idx on public.order_items (product_id);

create table public.settings (key text primary key, value text not null);
create table public.admins (user_id uuid primary key references auth.users(id) on delete cascade);
create table if not exists private.secrets (name text primary key, value text not null);   -- API'ye kapalı şema

create view public.v_appointments with (security_invoker = true) as
  select a.id, a.appt_date, a.appt_time, a.status, c.full_name, c.phone, c.email, p.name as plan, p.price
  from public.appointments a
  join public.customers c on c.id = a.customer_id
  join public.plans p on p.id = a.plan_id;

-- ===== YARDIMCI FONKSİYONLAR =====
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid()); $$;

-- Telegram'a mesaj (telefona bildirim). Hata olursa işlemi bozmaz.
create or replace function private.tg(msg text) returns void
language plpgsql security definer set search_path = public, private as $$
declare tok text; ids text; cid text;
begin
  select value into tok from private.secrets where name = 'telegram_token';
  select value into ids from private.secrets where name = 'telegram_chat_ids';
  if tok is null or ids is null then return; end if;
  foreach cid in array string_to_array(ids, ',') loop
    perform net.http_post(
      url     := 'https://api.telegram.org/bot' || tok || '/sendMessage',
      headers := '{"Content-Type":"application/json"}'::jsonb,
      body    := jsonb_build_object('chat_id', trim(cid), 'text', msg));
  end loop;
exception when others then null;
end $$;

-- E-posta (Resend API). Anahtar yoksa veya hata olursa sessizce atlanır.
create or replace function private.mail(p_to text, p_subject text, p_text text) returns void
language plpgsql security definer set search_path = public, private as $$
declare k text; f text;
begin
  select value into k from private.secrets where name = 'mail_api_key';
  select value into f from private.secrets where name = 'mail_from';
  if k is null or f is null or coalesce(p_to, '') = '' then return; end if;
  perform net.http_post(
    url     := 'https://api.resend.com/emails',
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || k),
    body    := jsonb_build_object('from', f, 'to', jsonb_build_array(p_to), 'subject', p_subject, 'text', p_text));
exception when others then null;
end $$;

create or replace function private.mail_owner(p_subject text, p_text text) returns void
language plpgsql security definer set search_path = public, private as $$
declare o text; a text;
begin
  select value into o from private.secrets where name = 'mail_owner';
  if o is null then return; end if;
  foreach a in array string_to_array(o, ',') loop perform private.mail(trim(a), p_subject, p_text); end loop;
end $$;

create or replace function private.addr() returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select value from public.settings where key = 'ad'), ''); $$;

-- ===== RANDEVU =====
create or replace function public.create_appointment(
  p_name text, p_phone text, p_plan_id smallint, p_date date, p_time time,
  p_note text default null, p_email text default null)
returns bigint language plpgsql security definer set search_path = public, private as $$
declare v_phone text := regexp_replace(coalesce(p_phone,''), '\D', '', 'g'); v_cid bigint; v_id bigint;
        v_today date := (now() at time zone 'Europe/Istanbul')::date;
        v_mail text := nullif(trim(coalesce(p_email,'')), '');
begin
  if left(v_phone,1) = '0' then v_phone := '90' || substr(v_phone,2);
  elsif length(v_phone) = 10 then v_phone := '90' || v_phone; end if;
  if char_length(trim(coalesce(p_name,''))) < 3 then raise exception 'Ad soyad gerekli'; end if;
  if v_phone !~ '^[0-9]{10,15}$' then raise exception 'Telefon numarası geçersiz'; end if;
  if v_mail is not null and v_mail !~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'E-posta geçersiz'; end if;
  if p_date is null or p_date < v_today or p_date > v_today + 180 then raise exception 'Tarih geçersiz'; end if;
  insert into customers(full_name, phone, email) values (trim(p_name), v_phone, v_mail)
    on conflict (phone) do update set full_name = excluded.full_name, email = coalesce(excluded.email, customers.email)
    returning id into v_cid;
  if (select count(*) from appointments where customer_id = v_cid and created_at > now() - interval '1 day') >= 5 then
    raise exception 'Bu numara için çok fazla randevu talebi var'; end if;
  insert into appointments(customer_id, plan_id, appt_date, appt_time, note)
    values (v_cid, p_plan_id, p_date, p_time, nullif(trim(coalesce(p_note,'')), '')) returning id into v_id;
  return v_id;
end $$;

-- TRIGGER: yeni randevu -> Telegram + sahibe e-posta + (e-posta verdiyse) müşteriye onay e-postası
create or replace function public.trg_notify_appointment() returns trigger
language plpgsql security definer set search_path = public, private as $$
declare c customers; p plans; v_msg text;
begin
  select * into c from customers where id = new.customer_id;
  select * into p from plans where id = new.plan_id;
  v_msg := format(E'Yeni randevu\nAd: %s\nTel: +%s\nE-posta: %s\nPaket: %s\nTarih: %s  Saat: %s%s',
    c.full_name, c.phone, coalesce(c.email, '-'), p.name, to_char(new.appt_date,'DD.MM.YYYY'), to_char(new.appt_time,'HH24:MI'),
    case when new.note is not null then E'\nNot: ' || new.note else '' end);
  perform private.tg('🗓 ' || v_msg);
  perform private.mail_owner('Yeni randevu: ' || c.full_name, v_msg);
  perform private.mail(c.email, 'Randevu talebin alındı - Fitness Club Şarköy',
    format(E'Merhaba %s,\n\nRandevu talebin alındı.\nPaket: %s\nTarih: %s  Saat: %s\n\nRandevun onaylandığında sana tekrar e-posta göndereceğiz.\n\nFitness Club Şarköy\n%s',
      c.full_name, p.name, to_char(new.appt_date,'DD.MM.YYYY'), to_char(new.appt_time,'HH24:MI'), private.addr()));
  return new;
end $$;
create trigger appointment_created after insert on public.appointments
  for each row execute function public.trg_notify_appointment();

-- TRIGGER: randevu durumu değişince müşteriye e-posta
create or replace function public.trg_appointment_status() returns trigger
language plpgsql security definer set search_path = public, private as $$
declare c customers;
begin
  select * into c from customers where id = new.customer_id;
  if new.status = 'Onaylandı' then
    perform private.mail(c.email, 'Randevun onaylandı - Fitness Club Şarköy',
      format(E'Merhaba %s,\n\n%s tarihinde saat %s için randevun onaylandı. Seni bekliyoruz.\n\nFitness Club Şarköy\n%s',
        c.full_name, to_char(new.appt_date,'DD.MM.YYYY'), to_char(new.appt_time,'HH24:MI'), private.addr()));
  elsif new.status = 'İptal' then
    perform private.mail(c.email, 'Randevun iptal edildi - Fitness Club Şarköy',
      format(E'Merhaba %s,\n\n%s tarihli randevun iptal edildi. Yeni bir randevu için bizimle iletişime geçebilirsin.\n\nFitness Club Şarköy',
        c.full_name, to_char(new.appt_date,'DD.MM.YYYY')));
  end if;
  return new;
end $$;
create trigger appointment_status_changed after update of status on public.appointments
  for each row when (old.status is distinct from new.status) execute function public.trg_appointment_status();

-- ===== REZERVASYON (SEPET) =====
-- Tek işlemde (transaction) stok düşer = ürünler müşteri adına ayrılır. Süre: settings.rz gün (varsayılan 3).
create or replace function public.create_order(p_name text, p_phone text, p_items jsonb, p_email text default null)
returns bigint language plpgsql security definer set search_path = public, private as $$
declare v_phone text := regexp_replace(coalesce(p_phone,''), '\D', '', 'g');
        v_cid bigint; v_oid bigint; it jsonb; v_pid bigint; v_qty int; v_price numeric; v_pname text;
        v_total numeric := 0; v_lines text := ''; v_exp timestamptz; v_exp_txt text;
        v_days int := coalesce((select nullif(value,'')::int from settings where key = 'rz'), 3);
        v_mail text := nullif(trim(coalesce(p_email,'')), '');
begin
  if left(v_phone,1) = '0' then v_phone := '90' || substr(v_phone,2);
  elsif length(v_phone) = 10 then v_phone := '90' || v_phone; end if;
  if char_length(trim(coalesce(p_name,''))) < 3 or v_phone !~ '^[0-9]{10,15}$' then
    raise exception 'Ad soyad veya telefon geçersiz'; end if;
  if v_mail is not null and v_mail !~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'E-posta geçersiz'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) not between 1 and 20 then
    raise exception 'Sepet geçersiz'; end if;
  insert into customers(full_name, phone, email) values (trim(p_name), v_phone, v_mail)
    on conflict (phone) do update set full_name = excluded.full_name, email = coalesce(excluded.email, customers.email)
    returning id into v_cid;
  v_exp := now() + make_interval(days => v_days);
  insert into orders(customer_id, expires_at) values (v_cid, v_exp) returning id into v_oid;
  for it in select value from jsonb_array_elements(p_items) loop
    v_pid := (it->>'product_id')::bigint;  v_qty := (it->>'qty')::int;
    if v_qty is null or v_qty not between 1 and 50 then raise exception 'Adet geçersiz'; end if;
    update products set stock = stock - v_qty
     where id = v_pid and active and price > 0 and (stock is null or stock >= v_qty)
     returning price, name into v_price, v_pname;
    if not found then raise exception 'Stok yetersiz veya ürün satışta değil (ürün no: %)', v_pid; end if;
    insert into order_items(order_id, product_id, quantity, unit_price) values (v_oid, v_pid, v_qty, v_price);
    v_total := v_total + v_price * v_qty;
    v_lines := v_lines || E'\n' || v_qty || ' x ' || v_pname;
  end loop;
  update orders set total = v_total where id = v_oid;
  v_exp_txt := to_char(v_exp at time zone 'Europe/Istanbul', 'DD.MM.YYYY HH24:MI');
  perform private.tg(format(E'🛒 Yeni rezervasyon: ürünleri ayır\nAd Soyad: %s\nTel: +%s%s\nToplam: %s TL\nSon teslim: %s', trim(p_name), v_phone, v_lines, v_total, v_exp_txt));
  perform private.mail_owner('Yeni rezervasyon: ' || trim(p_name),
    format(E'Ürünleri ayır\nAd Soyad: %s\nTel: +%s\nE-posta: %s%s\nToplam: %s TL\nSon teslim: %s', trim(p_name), v_phone, coalesce(v_mail,'-'), v_lines, v_total, v_exp_txt));
  perform private.mail(v_mail, 'Ürünlerin adına ayrıldı - Fitness Club Şarköy',
    format(E'Merhaba %s,\n\nSeçtiğin ürünler adına ayrıldı:%s\nToplam: %s TL\n\nÜrünleri %s tarihine kadar salonumuzdan teslim alıp ödeme yapabilirsin. Bu süre içinde alınmazsa ayırma otomatik iptal olur.\n\nFitness Club Şarköy\n%s',
      trim(p_name), v_lines, v_total, v_exp_txt, private.addr()));
  return v_oid;
end $$;

-- TRIGGER: rezervasyon iptal edilince ayrılan stok geri verilir (iptal geri alınırsa yeniden ayrılır) + e-posta
create or replace function public.trg_order_status() returns trigger
language plpgsql security definer set search_path = public, private as $$
declare c customers; why text;
begin
  if new.status = 'İptal' and old.status <> 'İptal' then
    update products p set stock = p.stock + oi.quantity
      from order_items oi where oi.order_id = new.id and oi.product_id = p.id and p.stock is not null;
    select * into c from customers where id = new.customer_id;
    why := coalesce(' (' || new.cancel_reason || ')', '');
    perform private.mail(c.email, 'Rezervasyonun iptal edildi - Fitness Club Şarköy',
      format(E'Merhaba %s,\n\nÜrün rezervasyonun iptal edildi%s. İstersen yeniden rezervasyon yapabilirsin.\n\nFitness Club Şarköy', c.full_name, why));
    perform private.mail_owner('Rezervasyon iptal: ' || c.full_name, format(E'Rezervasyon no %s iptal edildi%s. Stok geri verildi.', new.id, why));
  elsif old.status = 'İptal' and new.status <> 'İptal' then
    update products p set stock = p.stock - oi.quantity
      from order_items oi where oi.order_id = new.id and oi.product_id = p.id and p.stock is not null;
  end if;
  return new;
end $$;
create trigger order_status_changed after update of status on public.orders
  for each row when (old.status is distinct from new.status) execute function public.trg_order_status();

-- Süresi dolan rezervasyonları iptal eder (02b_zamanlayici.sql ile otomatik; yönetici girişinde de çalışır)
create or replace function public.expire_orders() returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  update orders set status = 'İptal', cancel_reason = 'süre doldu'
   where status in ('Yeni','Hazırlandı') and expires_at < now();
  get diagnostics n = row_count;
  return n;
end $$;

revoke all on function public.create_appointment(text,text,smallint,date,time,text,text) from public;
revoke all on function public.create_order(text,text,jsonb,text) from public;
revoke all on function public.expire_orders() from public;
grant execute on function public.create_appointment(text,text,smallint,date,time,text,text) to anon, authenticated;
grant execute on function public.create_order(text,text,jsonb,text) to anon, authenticated;
grant execute on function public.expire_orders() to authenticated;

-- ===== GÜVENLİK (Row Level Security) =====
alter table public.plans enable row level security;
alter table public.categories enable row level security;
alter table public.customers enable row level security;
alter table public.appointments enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.settings enable row level security;
alter table public.admins enable row level security;

create policy plans_oku      on public.plans      for select to anon, authenticated using (active or public.is_admin());
create policy categories_oku on public.categories for select to anon, authenticated using (true);
create policy products_oku   on public.products   for select to anon, authenticated using (active or public.is_admin());
create policy settings_oku   on public.settings   for select to anon, authenticated using (true);
create policy plans_yonet      on public.plans       for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy categories_yonet on public.categories  for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy products_yonet   on public.products    for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy settings_yonet   on public.settings    for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy customers_yonet  on public.customers   for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy appts_yonet      on public.appointments for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy orders_yonet     on public.orders      for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy items_yonet      on public.order_items for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy admins_kendi     on public.admins      for select to authenticated using (user_id = auth.uid());

revoke all on all tables in schema public from anon, authenticated;
grant select on public.plans, public.categories, public.products, public.settings to anon;
grant select, insert, update, delete on public.plans, public.categories, public.products, public.settings, public.customers,
  public.appointments, public.orders, public.order_items to authenticated;
grant select on public.admins, public.v_appointments to authenticated;
