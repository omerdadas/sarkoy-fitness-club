-- Ders / sunum için örnek sorgular
-- 1) JOIN: randevu listesi
select * from public.v_appointments order by appt_date, appt_time;
-- 2) GROUP BY + LEFT JOIN: pakete göre randevu sayısı (hiç randevusu olmayanlar da gelir)
select p.name, count(a.id) as randevu from public.plans p left join public.appointments a on a.plan_id = p.id group by p.name, p.months order by p.months;
-- 3) HAVING: birden fazla randevusu olan müşteriler
select c.full_name, count(*) as adet from public.customers c join public.appointments a on a.customer_id = c.id group by c.id having count(*) > 1;
-- 4) Günlük randevu sayısı
select appt_date, count(*) from public.appointments where status <> 'İptal' group by appt_date order by appt_date;
-- 5) En çok satan ürünler (3 tablo JOIN, SUM, LIMIT)
select p.name, sum(oi.quantity) as adet, sum(oi.quantity * oi.unit_price) as ciro
from public.order_items oi join public.products p on p.id = oi.product_id join public.orders o on o.id = oi.order_id
where o.status <> 'İptal' group by p.id order by adet desc limit 5;
-- 6) Sipariş toplamı kalemlerle tutuyor mu? (veri bütünlüğü kontrolü)
select o.id, o.total, sum(oi.quantity * oi.unit_price) as hesap from public.orders o join public.order_items oi on oi.order_id = o.id group by o.id having o.total <> sum(oi.quantity * oi.unit_price);
-- 7) Kritik stok
select name, stock from public.products where stock is not null and stock <= 5 order by stock;
-- 8) Alt sorgu: hiç sipariş vermemiş müşteriler
select full_name, phone from public.customers c where not exists (select 1 from public.orders o where o.customer_id = c.id);
-- 9) Aylık ciro
select date_trunc('month', created_at) as ay, sum(total) as ciro from public.orders where status <> 'İptal' group by 1 order by 1;
-- 10) Pencere fonksiyonu: ürünleri satış adedine göre sırala
select p.name, coalesce(sum(oi.quantity),0) as adet, rank() over (order by coalesce(sum(oi.quantity),0) desc) as sira
from public.products p left join public.order_items oi on oi.product_id = p.id group by p.id;
-- 11) Kategoriye göre ürün sayısı ve toplam stok (LEFT JOIN: boş kategoriler de gelir)
select c.name, count(p.id) as urun, coalesce(sum(p.stock),0) as stok from public.categories c left join public.products p on p.category_id = c.id group by c.id order by c.sort;
-- 12) Süresi dolmak üzere olan rezervasyonlar
select o.id, c.full_name, o.expires_at from public.orders o join public.customers c on c.id = o.customer_id where o.status in ('Yeni','Hazırlandı') and o.expires_at < now() + interval '1 day' order by o.expires_at;
