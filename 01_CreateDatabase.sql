-- ============================================
-- 🚍 Belediye Otobüs Filo Yönetim Sistemi
-- Veritabanı ve Tablo Oluşturma Scripti
-- SQL Server 2019+
-- ============================================

-- 1) Veritabanını oluştur
IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'BelediyeOtobus')
BEGIN
    CREATE DATABASE BelediyeOtobus;
END
GO

USE BelediyeOtobus;
GO

-- ============================================
-- TABLO 1: ARACLAR
-- Filo envanterindeki tüm araçların kaydı
-- ============================================
CREATE TABLE ARACLAR (
    arac_id         INT IDENTITY(1,1) PRIMARY KEY,
    plaka           VARCHAR(15)    NOT NULL UNIQUE,
    marka           VARCHAR(50)    NOT NULL,
    model           VARCHAR(50)    NOT NULL,
    uretim_yili     INT            NOT NULL,
    mevcut_km       DECIMAL(12,2)  NOT NULL DEFAULT 0,
    durum           VARCHAR(20)    NOT NULL DEFAULT 'Aktif',
    kayit_tarihi    DATE           NOT NULL DEFAULT GETDATE(),

    CONSTRAINT CK_Araclar_Durum CHECK (durum IN ('Aktif', 'Bakımda', 'Arızalı')),
    CONSTRAINT CK_Araclar_Km    CHECK (mevcut_km >= 0)
);
GO

-- Tablo açıklaması
EXEC sp_addextendedproperty 
    @name = N'MS_Description', 
    @value = N'Filo envanterindeki tüm otobüs ve araçların temel bilgilerini tutar.', 
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'ARACLAR';
GO

-- ============================================
-- TABLO 2: TEKNISYENLER
-- Bakım ve onarım yapan teknisyen kadrosu
-- ============================================
CREATE TABLE TEKNISYENLER (
    teknisyen_id    INT IDENTITY(1,1) PRIMARY KEY,
    ad_soyad        VARCHAR(100)   NOT NULL,
    uzmanlik_alani  VARCHAR(100)   NULL,
    max_esanli_ariza INT           NOT NULL DEFAULT 3,

    CONSTRAINT CK_Teknisyen_MaxAriza CHECK (max_esanli_ariza > 0)
);
GO

EXEC sp_addextendedproperty 
    @name = N'MS_Description', 
    @value = N'Arıza ve bakım işlemlerini gerçekleştiren teknisyen bilgilerini tutar.', 
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'TEKNISYENLER';
GO

-- ============================================
-- TABLO 3: ARIZALAR
-- Araçlarda tespit edilen arıza kayıtları
-- ============================================
CREATE TABLE ARIZALAR (
    ariza_id          INT IDENTITY(1,1) PRIMARY KEY,
    arac_id           INT            NOT NULL,
    teknisyen_id      INT            NULL,
    ariza_turu        VARCHAR(100)   NOT NULL,
    aciklama          NVARCHAR(MAX)  NULL,
    durum             VARCHAR(20)    NOT NULL DEFAULT 'Açık',
    acilis_tarihi     DATE           NOT NULL DEFAULT GETDATE(),
    kapanis_tarihi    DATE           NULL,
    iscilik_maliyeti  DECIMAL(12,2)  NOT NULL DEFAULT 0,

    CONSTRAINT CK_Ariza_Durum CHECK (durum IN (N'Açık', N'Parça Bekleniyor', N'Kapalı', N'İptal')),
    CONSTRAINT CK_Ariza_Maliyet CHECK (iscilik_maliyeti >= 0),

    CONSTRAINT FK_Ariza_Arac FOREIGN KEY (arac_id)
        REFERENCES ARACLAR(arac_id) ON DELETE NO ACTION,

    CONSTRAINT FK_Ariza_Teknisyen FOREIGN KEY (teknisyen_id)
        REFERENCES TEKNISYENLER(teknisyen_id) ON DELETE NO ACTION
);
GO

EXEC sp_addextendedproperty 
    @name = N'MS_Description', 
    @value = N'Araçlarda tespit edilen arıza kayıtlarını, durumlarını ve maliyetlerini tutar.', 
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'ARIZALAR';
GO

-- ============================================
-- TABLO 4: YEDEK_PARCALAR
-- Yedek parça stok envanteri
-- ============================================
CREATE TABLE YEDEK_PARCALAR (
    parca_id         INT IDENTITY(1,1) PRIMARY KEY,
    parca_adi        VARCHAR(150)   NOT NULL,
    stok_miktari     INT            NOT NULL DEFAULT 0,
    min_stok_seviyesi INT           NOT NULL DEFAULT 5,
    birim_fiyat      DECIMAL(12,2)  NOT NULL DEFAULT 0,

    CONSTRAINT CK_Parca_Stok    CHECK (stok_miktari >= 0),
    CONSTRAINT CK_Parca_MinStok CHECK (min_stok_seviyesi >= 0),
    CONSTRAINT CK_Parca_Fiyat   CHECK (birim_fiyat >= 0)
);
GO

EXEC sp_addextendedproperty 
    @name = N'MS_Description', 
    @value = N'Yedek parça stok bilgilerini, minimum seviye ve birim fiyatlarını tutar.', 
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'YEDEK_PARCALAR';
GO

-- ============================================
-- TABLO 5: ARIZA_PARCA
-- Arıza onarımında kullanılan parça detayları
-- ============================================
CREATE TABLE ARIZA_PARCA (
    id               INT IDENTITY(1,1) PRIMARY KEY,
    ariza_id         INT            NOT NULL,
    parca_id         INT            NOT NULL,
    kullanilan_adet  INT            NOT NULL DEFAULT 1,

    CONSTRAINT CK_ArizaParca_Adet CHECK (kullanilan_adet > 0),

    CONSTRAINT FK_ArizaParca_Ariza FOREIGN KEY (ariza_id)
        REFERENCES ARIZALAR(ariza_id) ON DELETE NO ACTION,

    CONSTRAINT FK_ArizaParca_Parca FOREIGN KEY (parca_id)
        REFERENCES YEDEK_PARCALAR(parca_id) ON DELETE NO ACTION
);
GO

EXEC sp_addextendedproperty 
    @name = N'MS_Description', 
    @value = N'Bir arıza onarımında hangi parçadan kaç adet kullanıldığını kaydeder (köprü tablo).', 
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'ARIZA_PARCA';
GO

-- ============================================
-- TABLO 6: BAKIM_PLANLARI
-- Km ve zaman bazlı çift tetikleyici bakım planları
-- ============================================
CREATE TABLE BAKIM_PLANLARI (
    bakim_id         INT IDENTITY(1,1) PRIMARY KEY,
    arac_id          INT            NOT NULL,
    km_esik          DECIMAL(12,2)  NOT NULL DEFAULT 10000,
    gun_esik         INT            NOT NULL DEFAULT 90,
    son_bakim_tarihi DATE           NOT NULL DEFAULT GETDATE(),
    son_bakim_km     DECIMAL(12,2)  NOT NULL DEFAULT 0,

    CONSTRAINT CK_Bakim_KmEsik  CHECK (km_esik > 0),
    CONSTRAINT CK_Bakim_GunEsik CHECK (gun_esik > 0),

    CONSTRAINT FK_Bakim_Arac FOREIGN KEY (arac_id)
        REFERENCES ARACLAR(arac_id) ON DELETE NO ACTION
);
GO

EXEC sp_addextendedproperty 
    @name = N'MS_Description', 
    @value = N'Araçların km ve gün bazlı çift tetikleyici periyodik bakım planlarını tutar.', 
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'BAKIM_PLANLARI';
GO

-- ============================================
-- TABLO 7: SEFERLER
-- Araçlara atanan sefer kayıtları
-- ============================================
CREATE TABLE SEFERLER (
    sefer_id         INT IDENTITY(1,1) PRIMARY KEY,
    arac_id          INT            NOT NULL,
    sefer_tarihi     DATE           NOT NULL DEFAULT GETDATE(),
    guzergah         VARCHAR(200)   NOT NULL,
    baslangic_km     DECIMAL(12,2)  NOT NULL,
    bitis_km         DECIMAL(12,2)  NULL,

    CONSTRAINT CK_Sefer_Km CHECK (bitis_km IS NULL OR bitis_km >= baslangic_km),

    CONSTRAINT FK_Sefer_Arac FOREIGN KEY (arac_id)
        REFERENCES ARACLAR(arac_id) ON DELETE NO ACTION
);
GO

EXEC sp_addextendedproperty 
    @name = N'MS_Description', 
    @value = N'Araçlara atanan sefer bilgilerini, güzergah ve km verilerini tutar.', 
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'SEFERLER';
GO

-- ============================================
-- FAYDALI INDEX'LER (Performans için)
-- ============================================
CREATE INDEX IX_Arizalar_AracId    ON ARIZALAR(arac_id);
CREATE INDEX IX_Arizalar_Durum     ON ARIZALAR(durum);
CREATE INDEX IX_Seferler_AracId    ON SEFERLER(arac_id);
CREATE INDEX IX_Seferler_Tarih     ON SEFERLER(sefer_tarihi);
CREATE INDEX IX_BakimPlanlari_Arac ON BAKIM_PLANLARI(arac_id);
CREATE INDEX IX_ArizaParca_Ariza   ON ARIZA_PARCA(ariza_id);
GO

PRINT '✅ Tüm tablolar ve kısıtlamalar başarıyla oluşturuldu!';
GO
