# HANDOFF — Proyek I2C Master Controller (Target ASIC Sky130A)

> Dokumen ini merangkum seluruh progres, aturan kerja, artefak, catatan teknis di luar spesifikasi protokol (`spec_i2c_master.txt`), serta tahap selanjutnya agar pengerjaan dapat langsung dilanjutkan di perangkat lain (misalnya laptop rumah) setelah `git pull`.
>
> **Terakhir diperbarui:** 31 Desember 2026  
> **Root repo Git:** `Modul i2c/`

---

## 1. Cara Memakai Dokumen Ini di Laptop Rumah

1. Jalankan `git pull` pada folder repo `Modul i2c`.
2. Buka folder `Modul i2c` sebagai workspace di Antigravity.
3. Buat chat baru, lalu kirim prompt singkat seperti:
   > *"Baca `HANDOFF.md` terlebih dahulu, patuhi semua aturan kerja di dalamnya, dan bantu saya lanjutkan ke tahap [sebutkan tahap yang ingin dikerjakan]."*
4. Untuk spesifikasi fungsional/protokol I2C itu sendiri, rujuk `docs/spec_i2c_master.txt` yang sudah disalin ke dalam repo ini.

---

## 2. Aturan & Preferensi Kerja (Wajib Diikuti Agent)

- **Terminologi:** Selalu gunakan istilah **Master** dan **Target** dalam penjelasan maupun dokumen baru (jangan gunakan kata "slave"). Nama file RTL/testbench lama seperti `tb/system/i2c_slave_model.v` tetap dipertahankan agar tidak merusak referensi.
- **Istilah timing I2C:** Gunakan `t_HD;STA`, `t_SU;STO`, `t_SU;DAT`, `t_HD;DAT`, `t_LOW`, `t_HIGH`, dan `t_BUF`. **Jangan** gunakan istilah `IO Delay` untuk timing bus I2C agar tidak rancu dengan constraint SDC (`set_input_delay` / `set_output_delay`) pada alur ASIC/STA.
- **Izin alat eksternal:** **Jangan** membuka atau menjalankan Vivado (maupun aplikasi eksternal berat lain yang tidak diminta) secara sepihak tanpa izin user terlebih dahulu.
- **Status dokumen Testplan v2:** Kolom `Hasil` pada `docs/Testplan Simulasi Top-Level I2C Master v2.docx` **sengaja dikosongkan** (diasumsikan belum dicatat ke dokumen laporan). **Jangan** mengisinya sampai user meminta secara eksplisit.
- **Standar diagram rangkaian Draw.io:**
  - Satu file `.drawio` terpisah per modul di `assets/diagram/`.
  - Ikuti gaya visual Modul 1–4 & 6: judul `Helvetica` 13pt Bold (`#0F2942`), nama port `Courier New` 13pt Bold, kotak FF putih dengan border `#5B21B6` 2px, segitiga `CLK` biru (`#DBEAFE` / `#1D4ED8`), label `RST` merah (`#DC2626`) di bawah kotak FF.
  - Untuk register dengan nilai reset selain `0`, **tulis eksplisit** di dalam blok FF: `RST (3'd7)` pada Modul 8 (`bit_cnt`) dan `RST (1'b1)` pada Modul 9 (`sda_sample`).
  - Tidak boleh ada label `CLR` atau `sclr`.
  - **Jangan** menyimpan file `.png` preview ke dalam `assets/diagram/`.
- **Gaya komunikasi:** Bahasa Indonesia yang ringkas, jelas, dan langsung ke inti.

---

## 3. Inventaris Lengkap Hasil Kerja & Progres Saat Ini

### A. RTL v2 (`rtl/`, 16 berkas — `rtl_list.f` sudah memuat 16 berkas)
Hierarki **2-level** murni struktural di top-level:
- `rtl/i2c_master_top.v` (top-level)
  - `rtl/control_path/i2c_control_path.v`
    - M05: `i2c_ctrl_fsm.v` — memakai atribut `(* fsm_encoding = "none" *)` untuk menjaga 4-bit binary encoding pada `state[3:0]`.
    - M11: `host_status_flags.v` — `busy`, `done`, `ack_error` teregister.
  - `rtl/datapath/i2c_datapath.v`
    - M01: `trigger_edge_detector.v`
    - M02: `input_sync_2ff.v` — memakai atribut `(* keep = "true" *)` pada kedua FF sinkronisasi (`sda_sync_0`, `sda_sync_1_r`).
    - M03: `tx_input_latch.v`
    - M04: `baud_quarter_cnt.v`
    - M06: `tx_frame_mux.v`
    - M07: `bidir_shift_reg.v`
    - M08: `bit_byte_cnt.v`
    - M09: `sda_sampler.v`
    - M10: `rx_data_latch.v`
    - M12: `scl_oe_gen.v` (sudah teregister pada RTL v2)
    - M13: `sda_oe_gen.v` (sudah teregister pada RTL v2)

Karakteristik utama RTL v2:
- Total **55 Flip-Flop 1-bit**.
- Seluruh register memakai **reset sinkron active-high (`rst`)** pada `posedge clk_sys`.
- `backup_v1/` serta dokumen laporan `docs/ringkasan_laporan_tahap_7.txt` dan `docs/ringkasan integrasi top level.txt` merupakan arsip untuk **RTL v1** (52 FF, 14 berkas, sebelum `scl_oe_gen` & `sda_oe_gen` teregister dan sebelum pengelompokan Control Path / Datapath). Oleh karena itu, **verifikasi statis (Verilator + Yosys) wajib diulang pada RTL v2**.

### B. Unit Test (`tb/unit/`, 13 berkas)
- Seluruh 13 testbench unit (`tb_trigger_edge_detector.v` s.d. `tb_sda_oe_gen.v`) sudah diselaraskan (termasuk tambahan durasi 99 siklus pada Modul 9–13, perapihan stimulus & waveform Modul 5) dan lulus simulasi unit.

### C. Verifikasi Sistem Top-Level (`tb/system/`)
- `tb/system/i2c_slave_model.v`: model perilaku Target I2C 7-bit (mendukung variasi alamat termasuk `7'h50`, `7'h68` MPU6050, `7'h00`, `7'h7F`).
- `tb/system/tb_i2c_master_top.v`: testbench sistem dasar (telah diaudit mendalam per siklus pada 18 transaksi multi-target).
- `tb/system/tb_i2c_master_top_testplan.v`: testbench komprehensif Verilog-2001 yang menguji seluruh **31 skenario** dari Testplan v2:
  - Kategori: **P-01..P-06** (data/kondisi benar), **N-01..N-11** (data/kondisi salah & fault injection), **E-01..E-10** (extreme case & state ilegal).
  - Pemisahan jalur eksekusi: **Jalur A** (perilaku DUT utuh), **Jalur B** (validasi monitor via fault injection), **Jalur C** (force state ilegal `4'd9..4'd15`).
  - Peningkatan & perbaikan yang sudah masuk: monitor granular (`mon_proto_en`, `mon_x_en`, `mon_wd_en`), cek `t_BUF >= 4700.0 ns`, cek jeda tepat 51 siklus `sda_oe` STOP→START (`P-05`), perbaikan `N-07(a)` (`clk_cnt == 5'd1`), reset pada seluruh **8 state aktif** termasuk `ST_START` (`E-01`), cek data Write pada `E-07(b)`, timeout global **40 ms**, dan penempatan `assign sda_in` setelah `endgenerate` (menghilangkan warning `VRFC 10-8913`).
  - **Hasil simulasi terakhir (Vivado 2025.1 XSIM):**
    - `xvlog`: 0 error, 0 warning.
    - `xelab -debug typical`: 0 error, 0 warning.
    - `xsim -runall`: **31/31 skenario PASS (0 error)** pada `15,546,450 ns` (`15.55 ms`).
    - Jalur B terkonfirmasi mencetak pesan `[FAIL][MON]` yang diharapkan: `N-09` (+2), `N-10` (+4, termasuk `t_BUF = 1000.0 ns`), `N-11` (+1).

### D. Dokumentasi (`docs/`)
- `spec_i2c_master.txt` — spesifikasi utama I2C Master Controller (disalin dari `note/`).
- `panduan_lengkap_protokol_i2c_dan_arsitektur_i2c_master_controller.md` — panduan teori protokol I2C & arsitektur (disalin dari `note/`).
- `Catatan Pentink i2c.txt` — catatan ringkas PDK Sky130A, CDC, strobe, dan arbitrasi (disalin dari root `Puput Magang/`; catatan: sebagian nama sinyal di file ini masih merujuk versi lama).
- `PPT_Perancangan_I2C_Master.pptx` — slide presentasi terbaru (disalin dari `pptx/`, 29 Des 2026).
- `Laporan Unit Testing I2C Master.docx` — dokumen sumber laporan unit test (disalin dari `doksli/`, berdampingan dengan versi `.pdf`).
- `Testplan Simulasi Top-Level I2C Master.docx` — Testplan v1 (arsip 5 halaman, jangan ditimpa).
- `Testplan Simulasi Top-Level I2C Master v2.docx` — Testplan v2 (3 halaman A4 ringkas, langsung daftar skenario + aturan monitor, 0 `IO Delay`, 0 `slave`, 0 `diperkirakan`, kolom `Hasil` sengaja masih kosong).
- `Testplan Simulasi Top-Level I2C Master v2 - Copy.docx` — salinan cadangan lokal yang dibuat user.
- `Progres I2C Master.docx`, `Laporan Unit Testing I2C Master.pdf`, `ringkasan_laporan_tahap_7.txt` (v1), `ringkasan integrasi top level.txt` (v1).

### E. Diagram Rangkaian Draw.io (`assets/diagram/`)
Seluruh diagram level modul (kecuali Modul 5) sudah lengkap dan tervalidasi:
- Modul 1–3: `modul1_trigger_edge_detector.drawio`, `modul2_input_synchronizer.drawio`, `modul3_input_latch_reg.drawio`.
- Modul 4: `modul4_baud_quarter_cnt_rst.drawio` (revisi minimal `CLR` → `RST` sesuai RTL v2); file asli `modul4_quarter_phase_counter.drawio` tetap utuh.
- Modul 5 (`i2c_ctrl_fsm`): sengaja **tidak** dibuat skematik gerbang (diwakili diagram FSM 9-state `assets/FSM_I2C_Controller_9State.drawio.png`).
- Modul 6: `modul6_byte_frame_mux.drawio`.
- Modul 7–13 (baru dibuat, tervalidasi XML: 0 duplikat, 0 referensi rusak, 0 `CLR`/`sclr`, serta sudah lulus inspeksi visual via render PNG):
  - `modul7_bidir_shift_reg.drawio`
  - `modul8_bit_byte_cnt.drawio` (dengan label eksplisit **`RST (3'd7)`**)
  - `modul9_sda_sampler.drawio` (dengan label eksplisit **`RST (1'b1)`**)
  - `modul10_rx_data_latch.drawio`
  - `modul11_host_status_flags.drawio`
  - `modul12_scl_oe_gen.drawio`
  - `modul13_sda_oe_gen.drawio`

---

## 4. Catatan Teknis, Batasan Desain & Celah yang Perlu Diingat

- **Overlap tarikan LOW 2.500 ns (Q3 bit ke-0):** Aman khusus untuk bus **open-drain**. Saat mengintegrasikan `scl_oe` dan `sda_oe` ke luar core/pad IO, **jangan** disambungkan ke driver push-pull karena akan memicu konflik jalur.
- **Silent reject saat bus sibuk (`sda_sync_1 == 0`):** Sesuai kontrak desain, Master menolak `start` secara diam-diam (`busy = 0`, `done = 0`, tanpa flag error khusus). Modul host yang mengendalikan IP ini wajib memverifikasi `busy == 1` setelah memberi pulsa `start`.
- **Karakteristik model Target (`i2c_slave_model.v`):** Model mengubah SDA `0 ns` setelah SCL turun, sedangkan Target fisik asli memiliki tunda propagasi. Lulus simulasi ini belum membuktikan ketahanan terhadap Target yang sangat lambat.
- **Label diagram gelombang lama:** Diagram gelombang lama yang masih memuat label `tHIGH` atau `IO Delay` pada Mode START/STOP perlu diselaraskan menjadi `t_HD;STA` (`5,0 us`) dan `t_SU;STO` (`5,0 us`) saat membuat laporan akhir.
- **Batas klaim verifikasi saat ini:** Seluruh hasil PASS sejauh ini masih berupa **RTL Behavioral Simulation (zero-delay)**. Lint Verilator pada RTL v2, cek latch & 55 FF Yosys pada RTL v2, sintesis Sky130A, Static Timing Analysis (STA), dan Gate-Level Simulation (GLS) **belum dilakukan**.

---

## 5. Tahap Selanjutnya & Persiapan Sebelum Eksekusi

### Tahap 1 — Finalisasi Dokumentasi Simulasi & Laporan Mentor (opsional/sesuai arahan mentor)
- Isi kolom `Hasil` pada `docs/Testplan Simulasi Top-Level I2C Master v2.docx` **ketika user sudah siap melaporkan hasil** (simpan atau konfirmasi sebelum mengubah).
- Selaraskan label diagram gelombang (`t_HD;STA`, `t_SU;STO`, `t_SU;DAT`, `t_HD;DAT`) dan rapikan dokumentasi/slide presentasi (bisa menyertakan skematik `modul1`–`modul13` dan `modul4_baud_quarter_cnt_rst.drawio`).
- *Persiapan:* konfirmasi format laporan ke mentor dan pastikan tidak ada revisi RTL tambahan.

### Tahap 2 — Verifikasi Statis Ulang pada RTL v2 (Wajib Sebelum Sintesis ASIC)
- Periksa kembali `rtl_list.f` agar seluruh 16 berkas RTL v2 di `rtl/`, `rtl/control_path/`, dan `rtl/datapath/` ikut terpakai dengan benar.
- Jalankan Verilator lint:
  ```bash
  verilator --lint-only -Wall --top-module i2c_master_top -f rtl_list.f
  ```
  Target: **0 error, 0 warning, 0 `UNOPTFLAT`** (catatan: evaluasi kembali penggunaan flag `-Wno-UNUSEDSIGNAL` jika muncul pada RTL v2).
- Jalankan Yosys elaborasi & hitung FF:
  ```bash
  yosys -p "read_verilog $(cat rtl_list.f); hierarchy -check -top i2c_master_top; proc; opt_clean; check -assert; simplemap; stat -top i2c_master_top"
  ```
  Target: **0 inferred latch, 0 async reset, 0 combinational loop, tepat 55 Flip-Flop 1-bit**.
- Perbarui ringkasan laporan pra-sintesis untuk RTL v2 (jangan menimpa arsip v1 jika masih dibutuhkan sebagai riwayat).
- *Persiapan:* siapkan lingkungan Linux/WSL dengan **Verilator** dan **Yosys** terpasang.

### Tahap 3 — Sintesis, STA, GLS & Layout ASIC PDK Sky130A (`sky130_fd_sc_hd`)
1. **Sintesis & Audit Netlist:**
   - Sintesis `i2c_master_top` ke library `sky130_fd_sc_hd`.
   - Periksa langsung netlist hasil sintesis untuk memastikan:
     - `(* keep = "true" *)` benar-benar mempertahankan kedua FF synchronizer (`sda_sync_0` dan `sda_sync_1_r`) dari optimasi.
     - `(* fsm_encoding = "none" *)` tetap menjaga 4-bit binary encoding pada `state[3:0]`.
2. **Constraint Waktu (SDC — `i2c_master_top.sdc`):**
   - Definisikan clock `clk_sys` 10 MHz (periode `100 ns`).
   - Tambahkan `set_input_delay` pada `rst` (karena reset sinkron) dan input host sinkron lainnya.
   - Tambahkan `set_false_path -from [get_ports sda_in]` agar jalur asinkron eksternal dikecualikan **tanpa** mematikan pemeriksaan jalur internal antar kedua FF synchronizer.
   - Tambahkan `set_output_delay` pada port keluaran.
3. **STA & Gate-Level Simulation (GLS):**
   - Jalankan Static Timing Analysis (setup/hold pada seluruh corner PVT yang ditargetkan).
   - Jalankan ulang testbench terhadap netlist hasil sintesis + model sel Verilog `sky130_fd_sc_hd` untuk memastikan tidak ada propagasi `1'bx` pasca-reset maupun pelanggaran timing.
4. **Physical Design (PnR → DRC/LVS → GDSII):**
   - Lanjutkan alur fisik (floorplan, placement, CTS, routing, DRC, LVS) melalui OpenLane2 / LibreLane.
- *Persiapan:* siapkan **WSL2/Linux + Docker/Nix + OpenLane2/LibreLane + PDK `sky130A`**, tentukan target area/die size/utilization/pinout, dan siapkan berkas `config.json` beserta `i2c_master_top.sdc`.

---

## 6. Panduan Slash Command (`/`) & Fitur Antigravity yang Berguna

- **Tidak ada command `/handoff` bawaan** di Antigravity — pendekatan terbaik untuk lintas perangkat adalah file `HANDOFF.md` di repo Git seperti ini.
- **`/learn`** (atau menyimpan aturan permanen di `.agents/rules/` di dalam repo): cocok untuk membuat aturan tetap (Master–Target, istilah timing, larangan jalankan Vivado tanpa izin, gaya Draw.io) ikut tersinkron lewat Git ke laptop rumah.
- **`/plan`** dan **`/grill-me`**: gunakan sebelum menyiapkan konfigurasi ASIC/SDC (`config.json`, strategi pinout/floorplan, corner PVT) agar semua keputusan desain disepakati dulu sebelum eksekusi.
- **`/goal`**: cocok untuk tugas multi-langkah yang panjang dan tuntas sekaligus (contoh: membuat batch beberapa diagram sekaligus atau audit menyeluruh).
- **`/boost`**: cocok untuk pekerjaan kompleks yang butuh analisis mendalam dan verifikasi ketat (seperti debugging STA/GLS atau audit netlist Sky130A).
- **`/compact`**: gunakan bila satu sesi chat mulai terasa terlalu panjang agar konteks diringkas dan tetap ringan.
