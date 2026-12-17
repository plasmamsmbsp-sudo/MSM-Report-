CREATE SCHEMA IF NOT EXISTS plasma_msm;

CREATE TABLE IF NOT EXISTS plasma_msm.msm_produksi_panen_restan (
    id BIGSERIAL PRIMARY KEY,
    workspace_id TEXT NOT NULL DEFAULT 'PLASMA_MSM' CHECK (workspace_id = 'PLASMA_MSM'),
    afdeling TEXT NOT NULL DEFAULT 'MSM' CHECK (afdeling = 'MSM'),
    tanggal DATE NOT NULL,
    blok TEXT NOT NULL,
    kemandoran TEXT NOT NULL,
    jjg INTEGER NOT NULL DEFAULT 0,
    brondolan_kg NUMERIC(10,2) NOT NULL DEFAULT 0,
    bjr_kg NUMERIC(10,2) NOT NULL DEFAULT 0,
    estimasi_tbs_kg NUMERIC(12,2) NOT NULL DEFAULT 0,
    restan_jjg INTEGER NOT NULL DEFAULT 0,
    keterangan TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS plasma_msm.msm_perawatan_realisasi (
    id BIGSERIAL PRIMARY KEY,
    workspace_id TEXT NOT NULL DEFAULT 'PLASMA_MSM' CHECK (workspace_id = 'PLASMA_MSM'),
    afdeling TEXT NOT NULL DEFAULT 'MSM' CHECK (afdeling = 'MSM'),
    tanggal DATE NOT NULL,
    blok TEXT NOT NULL,
    jenis_pekerjaan TEXT NOT NULL,
    target_ha NUMERIC(10,2) NOT NULL DEFAULT 0,
    realisasi_hi_ha NUMERIC(10,2) NOT NULL DEFAULT 0,
    realisasi_shi_ha NUMERIC(10,2) NOT NULL DEFAULT 0,
    bahan_alat TEXT,
    status TEXT DEFAULT 'Berjalan',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS plasma_msm.msm_inspeksi_ipd (
    id BIGSERIAL PRIMARY KEY,
    workspace_id TEXT NOT NULL DEFAULT 'PLASMA_MSM' CHECK (workspace_id = 'PLASMA_MSM'),
    afdeling TEXT NOT NULL DEFAULT 'MSM' CHECK (afdeling = 'MSM'),
    tanggal DATE NOT NULL,
    blok TEXT NOT NULL,
    sampel_pokok INTEGER NOT NULL DEFAULT 25,
    buah_lewat_matang INTEGER NOT NULL DEFAULT 0,
    buah_mentah INTEGER NOT NULL DEFAULT 0,
    brondolan_piringan TEXT,
    catatan TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE plasma_msm.msm_produksi_panen_restan ENABLE ROW LEVEL SECURITY;
ALTER TABLE plasma_msm.msm_perawatan_realisasi ENABLE ROW LEVEL SECURITY;
ALTER TABLE plasma_msm.msm_inspeksi_ipd ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS msm_only_produksi ON plasma_msm.msm_produksi_panen_restan;
CREATE POLICY msm_only_produksi ON plasma_msm.msm_produksi_panen_restan
    FOR ALL
    USING (workspace_id = 'PLASMA_MSM' AND afdeling = 'MSM')
    WITH CHECK (workspace_id = 'PLASMA_MSM' AND afdeling = 'MSM');

DROP POLICY IF EXISTS msm_only_perawatan ON plasma_msm.msm_perawatan_realisasi;
CREATE POLICY msm_only_perawatan ON plasma_msm.msm_perawatan_realisasi
    FOR ALL
    USING (workspace_id = 'PLASMA_MSM' AND afdeling = 'MSM')
    WITH CHECK (workspace_id = 'PLASMA_MSM' AND afdeling = 'MSM');

DROP POLICY IF EXISTS msm_only_ipd ON plasma_msm.msm_inspeksi_ipd;
CREATE POLICY msm_only_ipd ON plasma_msm.msm_inspeksi_ipd
    FOR ALL
    USING (workspace_id = 'PLASMA_MSM' AND afdeling = 'MSM')
    WITH CHECK (workspace_id = 'PLASMA_MSM' AND afdeling = 'MSM');
