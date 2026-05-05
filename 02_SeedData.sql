-- ============================================
-- 🚍 Belediye Otobüs Filo Yönetim Sistemi
-- Örnek Veri (Seed Data)
-- 01_CreateDatabase.sql çalıştırıldıktan sonra kullanın
-- ============================================

USE BelediyeOtobus;
GO

-- ============================================
-- 1) ARACLAR — 8 araç
-- ============================================
SET IDENTITY_INSERT ARACLAR ON;

INSERT INTO ARACLAR (arac_id, plaka, marka, model, uretim_yili, mevcut_km, durum, kayit_tarihi) VALUES
(1, '06 BB 001', 'Mercedes-Benz', 'Conecto',      2019, 145000.00, 'Aktif',    '2023-01-15'),
(2, '06 BB 002', 'MAN',           'Lion''s City',  2020,  98500.50, 'Aktif',    '2023-03-10'),
(3, '06 BB 003', 'BMC',           'Procity',       2018, 210300.00, 'Arızalı',  '2022-06-20'),
(4, '06 BB 004', 'Otokar',        'Kent C',        2021,  67200.00, 'Aktif',    '2023-08-01'),
(5, '06 BB 005', 'Mercedes-Benz', 'Citaro',        2017, 285000.75, 'Bakımda',  '2021-11-05'),
(6, '06 BB 006', 'Temsa',         'Avenue LF',     2022,  32100.00, 'Aktif',    '2024-02-14'),
(7, '06 BB 007', 'BMC',           'Neocity',       2020, 178600.00, 'Aktif',    '2023-05-22'),
(8, '06 BB 008', 'Otokar',        'Doruk T',       2016, 320500.00, 'Arızalı',  '2021-04-30');

SET IDENTITY_INSERT ARACLAR OFF;
GO

-- ============================================
-- 2) TEKNISYENLER — 5 teknisyen
-- ============================================
SET IDENTITY_INSERT TEKNISYENLER ON;

INSERT INTO TEKNISYENLER (teknisyen_id, ad_soyad, uzmanlik_alani, max_esanli_ariza) VALUES
(1, 'Ahmet Yılmaz',    'Motor ve Şanzıman',       3),
(2, 'Mehmet Kara',      'Fren ve Süspansiyon',     2),
(3, 'Hasan Demir',      'Elektrik ve Elektronik',  4),
(4, 'Ali Çelik',        'Karoseri ve Kaporta',     2),
(5, 'Mustafa Aydın',    'Genel Bakım',             5);

SET IDENTITY_INSERT TEKNISYENLER OFF;
GO

-- ============================================
-- 3) YEDEK_PARCALAR — 15 parça
-- (bazıları min stok altında → kritik stok)
-- ============================================
SET IDENTITY_INSERT YEDEK_PARCALAR ON;

INSERT INTO YEDEK_PARCALAR (parca_id, parca_adi, stok_miktari, min_stok_seviyesi, birim_fiyat) VALUES
-- Motor kategorisi
(1,  'Yağ Filtresi',              25,  10,    85.00),
(2,  'Hava Filtresi',             18,   8,   120.00),
(3,  'Yakıt Filtresi',             3,   5,   150.00),   -- ⚠️ Min stok altında
(4,  'Motor Kayışı (V-kayış)',     7,   4,   340.00),
(5,  'Turbo Hortumu',              2,   3,   780.00),   -- ⚠️ Min stok altında

-- Fren kategorisi
(6,  'Fren Balatası (Ön)',        12,   6,   450.00),
(7,  'Fren Balatası (Arka)',       9,   6,   420.00),
(8,  'Fren Diski',                 4,   3,   850.00),
(9,  'Fren Kaliperi',              1,   2,  1200.00),   -- ⚠️ Min stok altında

-- Elektrik kategorisi
(10, 'Akü (24V)',                  6,   3,  2500.00),
(11, 'Marş Motoru',                2,   2,  3200.00),
(12, 'Alternatör',                 3,   2,  2800.00),
(13, 'Far Ampulü (LED)',          30,  10,    65.00),
(14, 'Sigorta Kutusu',             8,   4,   180.00),
(15, 'Klima Kompresörü',           0,   2,  4500.00);  -- ⚠️ Stok yok!

SET IDENTITY_INSERT YEDEK_PARCALAR OFF;
GO

-- ============================================
-- 4) BAKIM_PLANLARI — 3 bakım planı
-- Biri km eşiğini doldurmuş, biri gün eşiğini
-- ============================================
SET IDENTITY_INSERT BAKIM_PLANLARI ON;

INSERT INTO BAKIM_PLANLARI (bakim_id, arac_id, km_esik, gun_esik, son_bakim_tarihi, son_bakim_km) VALUES
-- Araç 1: Son bakımdan bu yana 15.000 km gitmiş (eşik 10.000) → ⚠️ KM EŞİĞİ DOLMUŞ
(1, 1, 10000.00, 90, '2025-12-01', 130000.00),

-- Araç 3: Son bakım 150 gün önce (eşik 90 gün) → ⚠️ GÜN EŞİĞİ DOLMUŞ
(2, 3, 15000.00, 90, '2025-12-07', 205000.00),

-- Araç 6: Yeni araç, henüz bakım gerekmez → ✅ Normal
(3, 6, 10000.00, 90, '2026-04-01', 30000.00);

SET IDENTITY_INSERT BAKIM_PLANLARI OFF;
GO

-- ============================================
-- 5) ARIZALAR — 5 arıza kaydı
-- 1 Açık, 1 Parça Bekleniyor, 3 Kapalı
-- ============================================
SET IDENTITY_INSERT ARIZALAR ON;

INSERT INTO ARIZALAR (ariza_id, arac_id, teknisyen_id, ariza_turu, aciklama, durum, acilis_tarihi, kapanis_tarihi, iscilik_maliyeti) VALUES
-- Araç 3: Açık arıza → araç "Arızalı" durumda, sefere çıkamaz
(1, 3, 1, 'Motor Arızası',
   N'Motor çalışırken anormal ses geliyor. Turbo hortumunda çatlak tespit edildi.',
   N'Açık', '2026-04-28', NULL, 0.00),

-- Araç 8: Parça Bekleniyor → klima kompresörü stokta yok (parca_id=15, stok=0)
(2, 8, 3, 'Klima Arızası',
   N'Klima kompresörü yanmış. Yedek parça stokta bulunmuyor, sipariş verildi.',
   N'Parça Bekleniyor', '2026-04-25', NULL, 500.00),

-- Araç 1: Kapalı — fren bakımı tamamlandı
(3, 1, 2, 'Fren Aşınması',
   N'Ön fren balataları aşınmış, değiştirildi. Fren diski tolerans dahilinde.',
   N'Kapalı', '2026-03-10', '2026-03-11', 350.00),

-- Araç 2: Kapalı — elektrik arızası giderildi
(4, 2, 3, 'Elektrik Arızası',
   N'Sağ ön far yanmıyor. LED ampul değişimi yapıldı.',
   N'Kapalı', '2026-04-05', '2026-04-05', 100.00),

-- Araç 7: Kapalı — filtre değişimi
(5, 7, 5, 'Periyodik Bakım',
   N'Yağ ve hava filtresi periyodik değişimi yapıldı.',
   N'Kapalı', '2026-04-15', '2026-04-15', 200.00);

SET IDENTITY_INSERT ARIZALAR OFF;
GO

-- ============================================
-- 6) ARIZA_PARCA — Kullanılan parçalar
-- ============================================
SET IDENTITY_INSERT ARIZA_PARCA ON;

INSERT INTO ARIZA_PARCA (id, ariza_id, parca_id, kullanilan_adet) VALUES
(1, 3, 6, 2),    -- Arıza 3 (Fren): 2 adet ön fren balatası
(2, 4, 13, 1),   -- Arıza 4 (Far): 1 adet LED ampul
(3, 5, 1, 1),    -- Arıza 5 (Bakım): 1 adet yağ filtresi
(4, 5, 2, 1);    -- Arıza 5 (Bakım): 1 adet hava filtresi

SET IDENTITY_INSERT ARIZA_PARCA OFF;
GO

-- ============================================
-- 7) SEFERLER — 10 sefer kaydı
-- ============================================
SET IDENTITY_INSERT SEFERLER ON;

INSERT INTO SEFERLER (sefer_id, arac_id, sefer_tarihi, guzergah, baslangic_km, bitis_km) VALUES
(1,  1, '2026-05-01', 'Kızılay - Dikimevi - Mamak',           144800.00, 144850.00),
(2,  2, '2026-05-01', 'Ulus - Keçiören - Etlik',               98300.00,  98345.00),
(3,  4, '2026-05-01', 'AŞTİ - Söğütözü - Çayyolu',            67050.00,  67110.00),
(4,  6, '2026-05-01', 'Batıkent - Demetevler - Gar',           31950.00,  32010.00),
(5,  7, '2026-05-01', 'Sincan - Eryaman - Çayyolu',           178400.00, 178470.00),
(6,  1, '2026-05-02', 'Kızılay - Bahçelievler - Mesa',        144850.00, 144920.00),
(7,  2, '2026-05-02', 'Ulus - Yenimahalle - Ostim',            98345.00,  98420.00),
(8,  4, '2026-05-02', 'AŞTİ - Dikmen - Öveçler',              67110.00,  67165.00),
(9,  6, '2026-05-02', 'Batıkent - Mesa - Ümitköy',            32010.00,  32080.00),
(10, 7, '2026-05-02', 'Sincan - Elvankent - Etimesgut',      178470.00, 178550.00);

SET IDENTITY_INSERT SEFERLER OFF;
GO

-- ============================================
-- ✅ DOĞRULAMA SORGULARI
-- Verilerin doğru eklendiğini kontrol edin
-- ============================================

PRINT '--- TABLO KAYIT SAYILARI ---';
SELECT 'ARACLAR' AS Tablo, COUNT(*) AS Kayit FROM ARACLAR
UNION ALL SELECT 'TEKNISYENLER', COUNT(*) FROM TEKNISYENLER
UNION ALL SELECT 'YEDEK_PARCALAR', COUNT(*) FROM YEDEK_PARCALAR
UNION ALL SELECT 'BAKIM_PLANLARI', COUNT(*) FROM BAKIM_PLANLARI
UNION ALL SELECT 'ARIZALAR', COUNT(*) FROM ARIZALAR
UNION ALL SELECT 'ARIZA_PARCA', COUNT(*) FROM ARIZA_PARCA
UNION ALL SELECT 'SEFERLER', COUNT(*) FROM SEFERLER;
GO

-- Kritik stok altındaki parçalar
PRINT '--- ⚠️ KRİTİK STOK UYARISI ---';
SELECT parca_id, parca_adi, stok_miktari, min_stok_seviyesi
FROM YEDEK_PARCALAR
WHERE stok_miktari < min_stok_seviyesi;
GO

-- Bakım vadesi dolmuş araçlar
PRINT '--- ⚠️ BAKIM VADESİ DOLMUŞ ARAÇLAR ---';
SELECT a.plaka, bp.km_esik, bp.gun_esik,
       (a.mevcut_km - bp.son_bakim_km) AS km_fark,
       DATEDIFF(day, bp.son_bakim_tarihi, GETDATE()) AS gun_fark
FROM ARACLAR a
JOIN BAKIM_PLANLARI bp ON a.arac_id = bp.arac_id
WHERE (a.mevcut_km - bp.son_bakim_km) >= bp.km_esik
   OR DATEDIFF(day, bp.son_bakim_tarihi, GETDATE()) >= bp.gun_esik;
GO

-- Sefere uygun araçlar (açık arızası yok)
PRINT '--- ✅ SEFERE UYGUN ARAÇLAR ---';
SELECT arac_id, plaka, marka, model, durum
FROM ARACLAR
WHERE arac_id NOT IN (
    SELECT arac_id FROM ARIZALAR
    WHERE durum NOT IN (N'Kapalı', N'İptal')
);
GO

PRINT '✅ Örnek veriler başarıyla yüklendi!';
GO
