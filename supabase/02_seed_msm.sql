INSERT INTO plasma_msm.msm_produksi_panen_restan
  (workspace_id, afdeling, tanggal, blok, kemandoran, jjg, brondolan_kg, bjr_kg, estimasi_tbs_kg, restan_jjg, keterangan)
VALUES
  ('PLASMA_MSM', 'MSM', '2026-12-18', 'MSM-A01', 'Panen MSM (Mas Budi)', 420, 185, 16.4, 6888, 25, 'Langsir pagi berjalan lancar'),
  ('PLASMA_MSM', 'MSM', '2026-12-18', 'MSM-A02', 'Panen MSM (Mas Budi)', 385, 160, 15.8, 6083, 40, 'Menunggu truk langsir sore'),
  ('PLASMA_MSM', 'MSM', '2026-12-18', 'MSM-B01', 'Panen MSM (Mas Budi)', 310, 135, 17.0, 5270, 15, 'Kondisi TPH aman & rapi');

INSERT INTO plasma_msm.msm_perawatan_realisasi
  (workspace_id, afdeling, tanggal, blok, jenis_pekerjaan, target_ha, realisasi_hi_ha, realisasi_shi_ha, bahan_alat, status)
VALUES
  ('PLASMA_MSM', 'MSM', '2026-12-18', 'MSM-A03', 'Chemis Gawangan & CPT', 18.0, 6.5, 14.0, 'Glifosat, Metil M.', 'Berjalan'),
  ('PLASMA_MSM', 'MSM', '2026-12-18', 'MSM-B02', 'Manual Weeding / Piringan', 15.0, 5.0, 12.5, 'Garuk / Parang', 'Berjalan');
