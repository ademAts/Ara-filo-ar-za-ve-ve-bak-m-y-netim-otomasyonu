-- ============================================
-- 🚍 Belediye Otobüs Filo Yönetim Sistemi
-- Trigger, View ve Stored Procedure Tanımları
-- 01 ve 02 scriptlerinden sonra çalıştırın
-- ============================================

USE BelediyeOtobus;
GO

-- ============================================
-- VIEW 1: v_AktifAraclar
-- Açık arızası olmayan ve durumu 'Aktif' araçlar
-- Sefer planlama ekranında bu view kullanılır
-- ============================================
CREATE OR ALTER VIEW v_AktifAraclar
AS
SELECT 
    a.arac_id,
    a.plaka,
    a.marka,
    a.model,
    a.uretim_yili,
    a.mevcut_km,
    a.durum,
    a.kayit_tarihi
FROM ARACLAR a
WHERE a.durum = 'Aktif'
  AND a.arac_id NOT IN (
      SELECT arac_id 
      FROM ARIZALAR 
      WHERE durum NOT IN (N'Kapalı', N'İptal')
  );
GO

-- ============================================
-- VIEW 2: v_BakimGerekenAraclar
-- Km VEYA gün eşiğini dolduran araçlar
-- Çift tetikleyici mantığı burada uygulanır
-- ============================================
CREATE OR ALTER VIEW v_BakimGerekenAraclar
AS
SELECT 
    a.arac_id,
    a.plaka,
    a.marka,
    a.model,
    a.mevcut_km,
    bp.bakim_id,
    bp.km_esik,
    bp.gun_esik,
    bp.son_bakim_tarihi,
    bp.son_bakim_km,
    (a.mevcut_km - bp.son_bakim_km)                       AS km_fark,
    DATEDIFF(DAY, bp.son_bakim_tarihi, GETDATE())          AS gun_fark,
    CASE 
        WHEN (a.mevcut_km - bp.son_bakim_km) >= bp.km_esik 
         AND DATEDIFF(DAY, bp.son_bakim_tarihi, GETDATE()) >= bp.gun_esik
        THEN 'Her iki eşik de dolmuş'
        WHEN (a.mevcut_km - bp.son_bakim_km) >= bp.km_esik
        THEN 'Km eşiği dolmuş'
        WHEN DATEDIFF(DAY, bp.son_bakim_tarihi, GETDATE()) >= bp.gun_esik
        THEN 'Gün eşiği dolmuş'
    END AS bakim_sebebi
FROM ARACLAR a
INNER JOIN BAKIM_PLANLARI bp ON a.arac_id = bp.arac_id
WHERE (a.mevcut_km - bp.son_bakim_km) >= bp.km_esik
   OR DATEDIFF(DAY, bp.son_bakim_tarihi, GETDATE()) >= bp.gun_esik;
GO

-- ============================================
-- VIEW 3: v_FiloDurum (Bonus — filo özet)
-- Tüm araçların güncel durumunu tek bakışta gösterir
-- ============================================
CREATE OR ALTER VIEW v_FiloDurum
AS
SELECT 
    a.arac_id,
    a.plaka,
    a.marka,
    a.model,
    a.mevcut_km,
    a.durum AS arac_durum,
    -- Açık arıza sayısı
    (SELECT COUNT(*) FROM ARIZALAR ar 
     WHERE ar.arac_id = a.arac_id 
       AND ar.durum NOT IN (N'Kapalı', N'İptal')) AS acik_ariza_sayisi,
    -- Son sefer tarihi
    (SELECT MAX(sefer_tarihi) FROM SEFERLER s 
     WHERE s.arac_id = a.arac_id) AS son_sefer_tarihi,
    -- Bakım durumu
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM BAKIM_PLANLARI bp 
            WHERE bp.arac_id = a.arac_id
              AND ((a.mevcut_km - bp.son_bakim_km) >= bp.km_esik
                OR DATEDIFF(DAY, bp.son_bakim_tarihi, GETDATE()) >= bp.gun_esik)
        ) THEN 'Bakım Gerekli'
        ELSE 'Normal'
    END AS bakim_durumu
FROM ARACLAR a;
GO

-- ============================================
-- TRIGGER: trg_StokKontrol
-- Yedek parça stoku güncellenince min seviye
-- altına düşerse uyarı logu oluşturur
-- ============================================

-- Önce log tablosu oluştur (trigger'ın yazacağı yer)
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'STOK_UYARILARI')
BEGIN
    CREATE TABLE STOK_UYARILARI (
        uyari_id       INT IDENTITY(1,1) PRIMARY KEY,
        parca_id       INT NOT NULL,
        parca_adi      VARCHAR(150),
        stok_miktari   INT,
        min_stok_seviyesi INT,
        uyari_tarihi   DATETIME NOT NULL DEFAULT GETDATE(),
        mesaj          NVARCHAR(500)
    );
END
GO

CREATE OR ALTER TRIGGER trg_StokKontrol
ON YEDEK_PARCALAR
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Sadece stok_miktari değiştiğinde çalış
    IF UPDATE(stok_miktari)
    BEGIN
        -- Min stok altına düşen parçaları log tablosuna yaz
        INSERT INTO STOK_UYARILARI (parca_id, parca_adi, stok_miktari, min_stok_seviyesi, mesaj)
        SELECT 
            i.parca_id,
            i.parca_adi,
            i.stok_miktari,
            i.min_stok_seviyesi,
            N'⚠️ KRİTİK STOK: ' + i.parca_adi 
                + N' stoğu ' + CAST(i.stok_miktari AS NVARCHAR(10)) 
                + N' adede düştü (min: ' + CAST(i.min_stok_seviyesi AS NVARCHAR(10)) + N')'
        FROM inserted i
        INNER JOIN deleted d ON i.parca_id = d.parca_id
        WHERE i.stok_miktari < i.min_stok_seviyesi
          AND d.stok_miktari >= d.min_stok_seviyesi;  -- Daha önce üstündeydi, şimdi altına düştü
    END
END
GO

-- ============================================
-- TRIGGER: trg_KmValidasyon
-- Araç km güncellenirken yeni değer eskisinden
-- küçükse güncellemeyi engeller
-- ============================================
CREATE OR ALTER TRIGGER trg_KmValidasyon
ON ARACLAR
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF UPDATE(mevcut_km)
    BEGIN
        IF EXISTS (
            SELECT 1 
            FROM inserted i
            INNER JOIN deleted d ON i.arac_id = d.arac_id
            WHERE i.mevcut_km < d.mevcut_km
        )
        BEGIN
            RAISERROR(N'Hata: Yeni km değeri mevcut km değerinden küçük olamaz!', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END
END
GO

-- ============================================
-- STORED PROCEDURE: sp_ArizaKapat
-- Transaction içinde:
--   1. Arızayı kapat
--   2. Parça stoktan düş (varsa)
--   3. Stok kontrolü yap
--   4. Araçta başka açık arıza yoksa durumu Aktif yap
--
-- C# Kullanımı:
--   SqlCommand cmd = new SqlCommand("sp_ArizaKapat", conn);
--   cmd.CommandType = CommandType.StoredProcedure;
--   cmd.Parameters.AddWithValue("@ariza_id", 1);
--   cmd.Parameters.AddWithValue("@parca_id", 6);      // NULL olabilir
--   cmd.Parameters.AddWithValue("@kullanilan_adet", 2);
--   cmd.ExecuteNonQuery();
-- ============================================
CREATE OR ALTER PROCEDURE sp_ArizaKapat
    @ariza_id        INT,
    @parca_id        INT = NULL,
    @kullanilan_adet INT = 0
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @arac_id INT;
    DECLARE @mevcut_stok INT;
    DECLARE @min_stok INT;
    DECLARE @parca_adi VARCHAR(150);
    DECLARE @stok_uyari BIT = 0;

    -- Arıza var mı ve açık mı kontrol et
    SELECT @arac_id = arac_id 
    FROM ARIZALAR 
    WHERE ariza_id = @ariza_id AND durum NOT IN (N'Kapalı', N'İptal');

    IF @arac_id IS NULL
    BEGIN
        RAISERROR(N'Hata: Arıza bulunamadı veya zaten kapalı/iptal.', 16, 1);
        RETURN;
    END

    -- Parça gerekiyorsa stok kontrolü
    IF @parca_id IS NOT NULL AND @kullanilan_adet > 0
    BEGIN
        SELECT @mevcut_stok = stok_miktari, 
               @min_stok = min_stok_seviyesi,
               @parca_adi = parca_adi
        FROM YEDEK_PARCALAR 
        WHERE parca_id = @parca_id;

        IF @mevcut_stok IS NULL
        BEGIN
            RAISERROR(N'Hata: Belirtilen parça bulunamadı.', 16, 1);
            RETURN;
        END

        -- Stokta yeterli parça yoksa → Parça Bekleniyor
        IF @mevcut_stok < @kullanilan_adet
        BEGIN
            UPDATE ARIZALAR 
            SET durum = N'Parça Bekleniyor' 
            WHERE ariza_id = @ariza_id;

            RAISERROR(N'Stokta yeterli parça yok. Arıza "Parça Bekleniyor" durumuna alındı.', 10, 1);
            RETURN;
        END
    END

    -- === TRANSACTION BAŞLAT ===
    BEGIN TRANSACTION;
    BEGIN TRY

        -- 1) Arızayı kapat
        UPDATE ARIZALAR 
        SET durum = N'Kapalı', 
            kapanis_tarihi = GETDATE()
        WHERE ariza_id = @ariza_id;

        -- 2) Parça kullanıldıysa stoktan düş + kayıt ekle
        IF @parca_id IS NOT NULL AND @kullanilan_adet > 0
        BEGIN
            -- Stoktan düş
            UPDATE YEDEK_PARCALAR 
            SET stok_miktari = stok_miktari - @kullanilan_adet
            WHERE parca_id = @parca_id;

            -- Arıza-parça ilişkisini kaydet
            INSERT INTO ARIZA_PARCA (ariza_id, parca_id, kullanilan_adet)
            VALUES (@ariza_id, @parca_id, @kullanilan_adet);

            -- Stok kontrolü (trigger da çalışacak ama burada da bilgi döndür)
            SELECT @mevcut_stok = stok_miktari FROM YEDEK_PARCALAR WHERE parca_id = @parca_id;
            IF @mevcut_stok < @min_stok
                SET @stok_uyari = 1;
        END

        -- 3) Bu araçta başka açık arıza yoksa → durumu Aktif yap
        IF NOT EXISTS (
            SELECT 1 FROM ARIZALAR 
            WHERE arac_id = @arac_id 
              AND ariza_id <> @ariza_id
              AND durum NOT IN (N'Kapalı', N'İptal')
        )
        BEGIN
            UPDATE ARACLAR SET durum = 'Aktif' WHERE arac_id = @arac_id;
        END

        COMMIT TRANSACTION;

        -- Sonuç bilgisi döndür
        SELECT 
            'Başarılı' AS Sonuc,
            @ariza_id AS ArizaID,
            @arac_id AS AracID,
            @stok_uyari AS StokUyarisi,
            CASE WHEN @stok_uyari = 1 
                 THEN N'⚠️ ' + ISNULL(@parca_adi,'') + N' stoğu kritik seviyeye düştü!'
                 ELSE N'✅ İşlem tamamlandı.'
            END AS Mesaj;

    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- ============================================
-- STORED PROCEDURE: sp_SefereAta
-- Aracı sefere atar — açık arıza ve bakım
-- kontrolü yapar
-- ============================================
CREATE OR ALTER PROCEDURE sp_SefereAta
    @arac_id      INT,
    @guzergah     VARCHAR(200),
    @zorla_onay   BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @plaka VARCHAR(15);
    DECLARE @mevcut_km DECIMAL(12,2);

    SELECT @plaka = plaka, @mevcut_km = mevcut_km 
    FROM ARACLAR WHERE arac_id = @arac_id;

    IF @plaka IS NULL
    BEGIN
        RAISERROR(N'Hata: Araç bulunamadı.', 16, 1);
        RETURN;
    END

    -- 1) Açık arıza kontrolü — kesinlikle engelle
    IF EXISTS (
        SELECT 1 FROM ARIZALAR 
        WHERE arac_id = @arac_id AND durum NOT IN (N'Kapalı', N'İptal')
    )
    BEGIN
        RAISERROR(N'❌ Bu araçta açık arıza var! Sefere atanamaz.', 16, 1);
        RETURN;
    END

    -- 2) Bakım vadesi kontrolü — uyarı ver, zorla onay varsa devam
    IF EXISTS (
        SELECT 1 FROM BAKIM_PLANLARI bp
        INNER JOIN ARACLAR a ON bp.arac_id = a.arac_id
        WHERE bp.arac_id = @arac_id
          AND ((a.mevcut_km - bp.son_bakim_km) >= bp.km_esik
            OR DATEDIFF(DAY, bp.son_bakim_tarihi, GETDATE()) >= bp.gun_esik)
    )
    BEGIN
        IF @zorla_onay = 0
        BEGIN
            RAISERROR(N'⚠️ Bu aracın bakım vadesi dolmuş! Zorla onay için @zorla_onay=1 gönderin.', 10, 1);
            RETURN;
        END
        -- Zorla onay logla
        PRINT N'⚠️ UYARI: Bakım vadesi dolmuş araç zorla sefere atandı — ' + @plaka;
    END

    -- 3) Sefer kaydı oluştur
    INSERT INTO SEFERLER (arac_id, sefer_tarihi, guzergah, baslangic_km)
    VALUES (@arac_id, GETDATE(), @guzergah, @mevcut_km);

    SELECT 'Başarılı' AS Sonuc, 
           @plaka AS Plaka, 
           @guzergah AS Guzergah,
           @mevcut_km AS BaslangicKm;
END
GO

-- ============================================
-- ✅ DOĞRULAMA TESTLERİ
-- ============================================

-- View testleri
PRINT '--- v_AktifAraclar ---';
SELECT * FROM v_AktifAraclar;
GO

PRINT '--- v_BakimGerekenAraclar ---';
SELECT * FROM v_BakimGerekenAraclar;
GO

PRINT '--- v_FiloDurum ---';
SELECT * FROM v_FiloDurum;
GO

PRINT '✅ View, Trigger ve Stored Procedure nesneleri başarıyla oluşturuldu!';
GO
