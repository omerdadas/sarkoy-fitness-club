insert into public.plans(name, months, price) values ('1 Aylık',1,2000),('3 Aylık',3,5000),('6 Aylık',6,9000),('1 Yıllık',12,13000);
insert into public.categories(name, sort) values ('Protein Tozları',1),('Kreatinler',2),('Takviyeler',3),('Ekipmanlar',4),('Aksesuarlar',5);
insert into public.products(category_id, name, description, price, stock, sort)
select (select id from public.categories where name = v.cat), v.name, v.descr, v.price, v.stock, v.sort from (values
 ('Protein Tozları','Whey protein', E'Antrenman sonrası toparlanma ve günlük protein ihtiyacını tamamlamak için kullanılan protein tozu.\nSu veya sütle karıştırılarak tüketilir.\nKullanım miktarı için ürün etiketine bakın veya eğitmenlerimize danışın.', 1200, 12, 1),
 ('Kreatinler','Kreatin', E'Yüksek yoğunluklu antrenmanlarda güç ve performansı desteklemek için kullanılan takviye.\nKullanım miktarı için ürün etiketine bakın veya eğitmenlerimize danışın.', 600, 8, 2),
 ('Takviyeler','BCAA', E'Antrenman öncesinde veya sırasında tüketilen amino asit takviyesi.\nSuyla karıştırılarak içilir.', 700, 4, 3),
 ('Aksesuarlar','Shaker', 'Protein ve takviyeleri topaksız karıştırmak için sızdırmaz kapaklı, dayanıklı shaker.', 150, 25, 4),
 ('Ekipmanlar','Spor eldiveni', 'Ağırlık ve barfiks çalışmalarında kavramayı güçlendirir, avuç içini korur.', 250, 15, 5),
 ('Aksesuarlar','Spor havlusu', 'Antrenman sırasında teri almak için hafif, hızlı kuruyan havlu.', 200, 20, 6)
) as v(cat, name, descr, price, stock, sort);
insert into public.settings(key, value) values
 ('ab','Fitness Club Şarköy, Şarköy’de spor yapmak isteyen herkes için açık bir spor salonu. Üyelik paketlerimizi inceleyebilir, online randevu alarak salonu görmeye gelebilir ve sana uygun başlangıç planını birlikte konuşabilirsin.'),
 ('ht','Antrenmana bugün başla.'),
 ('hp','Fitness Club Şarköy’de üyelik için online randevunu al, salonu gez, sana uygun başlangıç planını birlikte belirleyelim.'),
 ('ph',''),('ho','09:00'),('hk','21:00'),('cg',''),('ct','true'),('rz','3'),('wp',''),('mp',''),('abi',''),('ig',''),('wh',''),('ia',''),('ga',''),('sa','true'),
 ('ad','Camikebir, Arif Hikmet Cd. No:24/a, 59800 Şarköy/Tekirdağ');
