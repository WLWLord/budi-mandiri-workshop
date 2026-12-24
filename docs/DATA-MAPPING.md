# Pemetaan data AppSheet → PostgreSQL (konsep staging awal)

Berdasarkan header sheet Menu (4).xlsx yang diperiksa, tanpa menyalin isi record atau credential.

| Sheet AppSheet | PostgreSQL | Catatan |
|---|---|---|
| Karyawan, Login | users, sessions, technicians | Password bcrypt baru, jangan impor password lama; teknisi bukan user yang login. |
| Customer | customers, vehicles | Plat terstandardisasi; nomor HP opsional dan izin WA. |
| Inventory, Harga Jual, Update Harga Beli, Sheet10 | products, stocks | Stok per BM1, BM2, BM3; pemetaan BM3 harus diverifikasi berdasarkan sumber nyata. |
| Sales, Sales Detail, Sales Detail Jasa | sales, sale_items | Harga dan kategori service snapshot; ID baru staging. |
| PO | purchase_orders, po_lines | Validasi branch, produk, saldo pesanan. |
| Pembelian, Pembelian Detail | stock_receipts | Tahap awal fokus penerimaan barang; pembayaran pemasok belum lengkap. |
| Return, Return Detail | stock_returns | Retur ke pemasok. |
| SPK, Print SPK | endpoint /api/spk | PDF on-demand; arsip privat belum diimplementasikan. |
| Laporan, Print Harian, Laporan Penjualan, LAPORAN_HARIAN | query reports, PDF report-print | Per tanggal WIB dan scope cabang. |
| Servis Reminder, SReminder | CTE latestOil, reminder_log | Terakhir per plat global + enam bulan; dry-run. |
| Biaya Operasional, Cicilan, Cicilan Pembelian, Laporan Pembelian | belum lengkap | Modul follow-up. |

Saat migrasi, lakukan backup data, normalisasi ID, deduplikasi pelanggan/plat, stock reconciliation tiap cabang, dan validasi harga sebelum impor. Dilarang menggunakan file AppSheet asli di repository staging.
