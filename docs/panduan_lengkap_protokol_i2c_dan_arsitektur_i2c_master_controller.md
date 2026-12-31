# Panduan Lengkap Protokol I2C \& Arsitektur I2C Master Controller

Dokumen ini merangkum keseluruhan materi pembahasan dari konsep dasar protokol komunikasi I2C, spesifikasi fisik dan *timing*, arsitektur modular I2C Master Controller (Modul 1 hingga Modul 9), hingga kaidah dasar sintesis RTL menggunakan Verilog.

## Bagian 1: Konsep Dasar Protokol I2C

### 1.1 Definisi dan Tujuan Utama

**I2C (*Inter-Integrated Circuit*)** adalah protokol komunikasi serial sinkron dua arah (*half-duplex*) yang dirancang untuk menghubungkan satu atau lebih chip pengendali (**Master / Controller**) dengan banyak perangkat periferal (**Target / Slave**) hanya menggunakan dua jalur kabel utama.

* **Tujuan Utama:** Menghemat penggunaan pin I/O pada mikrokontroler, FPGA, maupun IC saat berkomunikasi jarak pendek di dalam satu papan sirkuit (PCB), seperti mengakses sensor suhu, EEPROM, RTC, atau layar OLED.
* **Sistem Pengalamatan:** Karena tidak memiliki pin *Chip Select* (CS) terpisah seperti SPI, setiap perangkat Target di dalam satu bus memiliki alamat unik (umumnya **7-bit**, mendukung hingga 112 alamat perangkat valid, atau **10-bit**).
* **Kelas Kecepatan:**

  * *Standard Mode:* hingga **100 kbps** (100 kHz) $\\rightarrow$ *Digunakan pada desain proyek ini*.
  * *Fast Mode:* hingga **400 kbps**.
  * *Fast Mode Plus:* hingga **1 Mbps**.
  * *High-Speed Mode:* hingga **3,4 Mbps**.

### 1.2 Perbandingan I2C, SPI, dan UART

|Karakteristik|I2C|SPI|UART|
|-|-|-|-|
|**Jumlah Kabel Utama**|**2** (`SDA`, `SCL`)|**4+** (`MOSI`, `MISO`, `SCLK`, `CS`)|**2** (`TX`, `RX`)|
|**Sinkronisasi**|Sinkron (jalur `SCL` dari Master)|Sinkron (jalur `SCLK` dari Master)|Asinkron (tanpa *clock*, memakai *baud rate*)|
|**Arah Komunikasi**|*Half-duplex* (bergantian di 1 jalur data)|*Full-duplex* (kirim \& terima serentak)|*Full-duplex* (kirim \& terima serentak)|
|**Pemilihan Perangkat**|**Alamat unik (7-bit / 10-bit)**|Pin **Chip Select (`CS`)** terpisah per perangkat|*Point-to-point* (hanya 2 perangkat)|
|**Kecepatan Transfer**|Rendah – Menengah (100 kHz – 3,4 MHz)|Sangat Tinggi (puluhan MHz)|Rendah (9.600 – 115.200 bps)|

## Bagian 2: Arsitektur Fisik Bus \& Aturan Sinyal

### 2.1 Jalur Bus dan Mekanisme Open-Drain

Bus I2C terdiri dari dua jalur sinyal aktif (ditambah referensi `GND` bersama):

1. **`SCL` (*Serial Clock*):** Sinyal detak sinkronisasi yang dibangkitkan oleh Master.
2. **`SDA` (*Serial Data*):** Jalur lalu lintas data dua arah antara Master dan Target.

Kedua jalur menggunakan konfigurasi **open-drain** (atau *open-collector*) yang wajib dihubungkan ke tegangan sumber ($V\_{DD}$) melalui **resistor pull-up** eksternal:

* **Kondisi Bus Idle:** Saat tidak ada transaksi, tidak ada perangkat yang menarik jalur. Resistor *pull-up* menarik kedua jalur sehingga **`SDA = HIGH` (`1`)** dan **`SCL = HIGH` (`1`)**.
* **Mengirim Logika `0` (Dominan):** Perangkat menyambungkan jalur langsung ke `GND` (menarik tegangan turun ke `LOW`).
* **Mengirim Logika `1` (Resesif):** Perangkat **tidak** mendorong tegangan $V\_{DD}$ secara paksa, melainkan melepas jalur ke kondisi **High-Impedance (`High-Z` / `Z`)** dengan mematikan *output enable* (`oe = 0`). Resistor *pull-up* yang bertugas menaikkan tegangan kembali ke `HIGH`.
* **Fungsi Keamanan:** Arsitektur *wired-AND* ini mencegah hubungan singkat (*bus contention*) apabila dua perangkat secara tidak sengaja mengirimkan level logika berlawanan secara bersamaan.

### 2.2 Aturan Validitas Data vs Kondisi START \& STOP

* **Aturan Validitas Data:** Selama fase transfer bit (alamat maupun data), level tegangan **`SDA` hanya boleh berubah saat `SCL` bernilai `LOW`**, dan **wajib bertahan stabil saat `SCL` bernilai `HIGH`** (saat penerima mencuplik bit).
* **Kondisi START (`S`):** Satu-satunya pengecualian pertama $\\rightarrow$ **`SDA` bertransisi turun (`HIGH`** $\\rightarrow$ **`LOW`) saat `SCL` berada pada kondisi `HIGH`**. Menandakan transaksi dimulai dan seluruh Target wajib bersiap mendengar.
* **Kondisi STOP (`P`):** Satu-satunya pengecualian kedua $\\rightarrow$ **`SDA` bertransisi naik (`LOW`** $\\rightarrow$ **`HIGH`) saat `SCL` berada pada kondisi `HIGH`**. Menandakan transaksi berakhir dan bus kembali ke kondisi *idle*.

### 2.3 Struktur Frame 9-Bit dan Alur Transaksi

Setiap paket informasi di bus I2C selalu terdiri dari **9 siklus `SCL`**:

1. **8 Bit Pertama:** Dikirim berurutan mulai dari **MSB (Bit ke-7)** hingga **LSB (Bit ke-0)**.
2. **Bit ke-9 (`ACK` / `NACK`):** Pengirim melepas jalur `SDA` (`High-Z`), lalu penerima memberi konfirmasi:

   * **`ACK` (*Acknowledge* = `0`):** Penerima menarik `SDA` ke `LOW` (pesan diterima).
   * **`NACK` (*Not Acknowledge* = `1`):** `SDA` dibiarkan `HIGH` (alamat tidak cocok, Target sibuk, atau sinyal penghentian baca oleh Master).

#### Alur Transaksi Write (`R/W = 0`)

1. Master membangkitkan kondisi **START**.
2. Master mengirim **7-bit Alamat Target** + bit **`0` (Write)**.
3. Target yang sesuai membalas dengan **`ACK` (`0`)**.
4. Master mengirim **8-bit Data** yang ingin ditulis.
5. Target membalas dengan **`ACK` (`0`)**.
6. Master membangkitkan kondisi **STOP**.

#### Alur Transaksi Read (`R/W = 1`)

1. Master membangkitkan kondisi **START**.
2. Master mengirim **7-bit Alamat Target** + bit **`1` (Read)**.
3. Target yang sesuai membalas dengan **`ACK` (`0`)**.
4. **Target** mengambil alih jalur `SDA` dan mengirimkan **8-bit Data** (sementara Master tetap membangkitkan detak `SCL`).
5. Setelah menerima bit ke-8, **Master sengaja mengirim `NACK` (`1`)** pada detak `SCL` ke-9 agar Target tahu proses baca selesai dan segera melepas jalur `SDA`.
6. Master membangkitkan kondisi **STOP**.

## Bagian 3: Spesifikasi Timing \& Terminologi Teknis Desain

### 3.1 Pembagian Waktu Kuarter (100 kHz dari Clock Sistem 10 MHz)

* **Frekuensi Clock Sistem (`clk\\\\\\\\\\\\\\\_sys`):** $10\\text{ MHz}$ ($T\_{sys} = 100\\text{ ns}$).
* **Frekuensi Target (`SCL`):** $100\\text{ kHz}$ ($T\_{SCL} = 10\\text{ }\\mu\\text{s}$).
* **Rasio Pembagi:** Dibutuhkan tepat $100$ **siklus `clk\\\\\\\\\\\\\\\_sys`** untuk membentuk 1 periode bit `SCL`.
* **Arsitektur 4 Kuarter (`Q0` – `Q3`):** Satu periode bit ($100$ siklus) dibagi rata menjadi **4 kuarter**, masing-masing berdurasi $25$ **siklus `clk\\\\\\\\\\\\\\\_sys`** (indeks `clk\\\\\\\\\\\\\\\_cnt` dari `0` sampai `24`):

  * **`Q0` (Siklus `0..24`):** `SCL = LOW` ($25$ siklus pertama). Perubahan nilai `SDA` dilakukan di awal fase ini.
  * **`Q1` (Siklus `25..49`):** `SCL = HIGH` ($25$ siklus pertama).
  * **`Q2` (Siklus `50..74`):** `SCL = HIGH` ($25$ siklus kedua). **Awal `Q2` (siklus ke-50)** menjadi titik pencuplikan (*sampling*) `SDA` karena berada tepat di tengah durasi `SCL = HIGH` (margin aman $25$ siklus setelah `SCL` naik dan $25$ siklus sebelum `SCL` turun).
  * **`Q3` (Siklus `75..99`):** `SCL = LOW` ($25$ siklus kedua).

### 3.2 Standarisasi Terminologi Desain (Hasil Review)

* **Timing Pulsa `SCL`:** Menggunakan istilah durasi pulsa rendah $t\_{LOW} = 50$ **siklus `clk\\\\\\\\\\\\\\\_sys`** (`Q0` + `Q3`) dan durasi pulsa tinggi $t\_{HIGH} = 50$ **siklus `clk\\\\\\\\\\\\\\\_sys`** (`Q1` + `Q2`), menggantikan istilah *hold time* pada pembangkitan clock.
* **Margin Jalur Output:** Menggunakan istilah **IO delay** untuk jeda waktu kestabilan sinyal pada jalur output, menggantikan istilah *setup time* yang hanya berlaku pada input *flip-flop*.
* **Status Penyimpanan Register:** Menggunakan istilah **`(Retain)`** atau **`(Tetap)`** saat register mempertahankan nilainya pada siklus clock tertentu, menggantikan istilah `(Hold)`.

## Bagian 4: Bedah Arsitektur Modular I2C Master Controller (Modul 1 – 9)

Seluruh desain bekerja dalam satu domain clock sinkron (`posedge clk\\\\\\\\\\\\\\\_sys`) dengan *synchronous active-high reset* (`rst == 1`).

### Modul 1: Trigger Edge Detector (`FC-1A` \& `FC-1B`)

* **Fungsi:** Mengubah sinyal perintah `start` dari Host yang durasinya bisa panjang/tidak menentu menjadi pulsa pemicu `start\\\\\\\\\\\\\\\_pulse` selebar tepat **1 siklus `clk\\\\\\\\\\\\\\\_sys`**.
* **Struktur:**

  * `FC-1A` (*Sequential*): Register 1-bit `start\\\\\\\\\\\\\\\_d` menyimpan nilai `start` satu siklus sebelumnya (`start\\\\\\\\\\\\\\\_d <= start`).
  * `FC-1B` (*Combinational*): Gerbang logika `start\\\\\\\\\\\\\\\_pulse = start \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& !start\\\\\\\\\\\\\\\_d`. Hanya bernilai `1` pada saat transisi naik (`0 -> 1`) dari input `start`.

### Modul 2: 2-FF Synchronizer (`FC-2`)

* **Fungsi:** Mencegah fenomena ***metastability*** akibat masuknya sinyal eksternal asinkron `sda\\\\\\\\\\\\\\\_in` ke dalam domain `clk\\\\\\\\\\\\\\\_sys`.
* **Struktur:** Dua tahap *D-Flip-Flop* seri (`sda\\\\\\\\\\\\\\\_sync\\\\\\\\\\\\\\\_0 <= sda\\\\\\\\\\\\\\\_in` dan `sda\\\\\\\\\\\\\\\_sync\\\\\\\\\\\\\\\_1 <= sda\\\\\\\\\\\\\\\_sync\\\\\\\\\\\\\\\_0`).
* **Catatan Kritis:** Nilai reset kedua register diset ke **`1'b1`** (bukan `0`) agar selaras dengan kondisi fisik *idle* bus I2C yang ditarik *high* oleh resistor *pull-up*, sehingga mencegah false-detection kondisi START saat sistem di-reset.

### Modul 3: Main FSM Controller (`FC-3`)

Mengatur alur transaksi 9 state:
`ST\\\\\\\\\\\\\\\_IDLE` $\\rightarrow$ `ST\\\\\\\\\\\\\\\_START` $\\rightarrow$ `ST\\\\\\\\\\\\\\\_ADDR` $\\rightarrow$ `ST\\\\\\\\\\\\\\\_ADDR\\\\\\\\\\\\\\\_ACK` $\\rightarrow$ (`ST\\\\\\\\\\\\\\\_WRITE` $\\rightarrow$ `ST\\\\\\\\\\\\\\\_WRITE\\\\\\\\\\\\\\\_ACK` atau `ST\\\\\\\\\\\\\\\_READ` $\\rightarrow$ `ST\\\\\\\\\\\\\\\_READ\\\\\\\\\\\\\\\_NACK`) $\\rightarrow$ `ST\\\\\\\\\\\\\\\_STOP` $\\rightarrow$ `ST\\\\\\\\\\\\\\\_IDLE`.

* Jika pada `ST\\\\\\\\\\\\\\\_ADDR\\\\\\\\\\\\\\\_ACK` atau `ST\\\\\\\\\\\\\\\_WRITE\\\\\\\\\\\\\\\_ACK` hasil bacaan `sda\\\\\\\\\\\\\\\_sample == 1` (NACK), FSM langsung melompat ke `ST\\\\\\\\\\\\\\\_STOP` untuk membatalkan transaksi secara aman.

### Modul 4: Bit-Rate \& Quarter-Phase Counter (`FC-4A`, `FC-4B`, `FC-4C`, `FC-4D`)

* **`timer\\\\\\\\\\\\\\\_en`:** Aktif (`1`) di semua state kecuali `ST\\\\\\\\\\\\\\\_IDLE`. Saat `ST\\\\\\\\\\\\\\\_IDLE`, seluruh pencacah di-reset ke `0`.
* **`clk\\\\\\\\\\\\\\\_cnt` (5-bit):** Menghitung dari `0` sampai `24` ($25$ siklus per kuarter).
* **`q\\\\\\\\\\\\\\\_step` (2-bit):** Menghitung indeks kuarter `0 -> 1 -> 2 -> 3` setiap kali `clk\\\\\\\\\\\\\\\_cnt == 5'd24`.
* **`bit\\\\\\\\\\\\\\\_done` (*Combinational*):** Bernilai `1'b1` tepat selama 1 siklus pada akhir bit ke-100 (`(q\\\\\\\\\\\\\\\_step == 2'd3) \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (clk\\\\\\\\\\\\\\\_cnt == 5'd24)`).

### Modul 5: Input Latching Registers (`FC-5`)

* **Fungsi:** Mengunci input konfigurasi dari Host (`addr`, `rw`, `tx\\\\\\\\\\\\\\\_data`) ke dalam register internal (`addr\\\\\\\\\\\\\\\_reg`, `rw\\\\\\\\\\\\\\\_reg`, `tx\\\\\\\\\\\\\\\_data\\\\\\\\\\\\\\\_reg`) tepat saat transaksi dimulai (`state == ST\\\\\\\\\\\\\\\_IDLE \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& start\\\\\\\\\\\\\\\_pulse`), sehingga transaksi tetap aman meskipun Host mengubah nilai input di tengah jalan.

### Modul 6: Frame Multiplexer (`FC-6: frame\\\\\\\\\\\\\\\_mux`)

* **Fungsi:** Multiplexer kombinasional 8-bit (*3-to-1*) yang menyiapkan paket paralel sebelum dimuat ke `shift\\\\\\\\\\\\\\\_reg`:

  * Jika `state == ST\\\\\\\\\\\\\\\_ADDR`: memilih gabungan `{addr\\\\\\\\\\\\\\\_reg\\\\\\\\\\\\\\\[6:0], rw\\\\\\\\\\\\\\\_reg}`.
  * Jika `state == ST\\\\\\\\\\\\\\\_WRITE`: memilih `tx\\\\\\\\\\\\\\\_data\\\\\\\\\\\\\\\_reg`.
  * Selain keduanya: menghasilkan `8'h00`.

### Modul 7: Shift Register (`FC-7: shift\\\\\\\\\\\\\\\_reg`)

* **Fungsi:** Register PISO (*Parallel-In Serial-Out*) sekaligus SIPO (*Serial-In Parallel-Out*) selebar 8-bit.
* **Alur Logika per Siklus `posedge clk\\\\\\\\\\\\\\\_sys`:**

  1. **Reset (`rst == 1`):** `shift\\\\\\\\\\\\\\\_reg <= 8'h00`.
  2. **Parallel Load (`((state == ST\\\\\\\\\\\\\\\_ADDR) || (state == ST\\\\\\\\\\\\\\\_WRITE)) \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (q\\\\\\\\\\\\\\\_step == 2'd0) \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (clk\\\\\\\\\\\\\\\_cnt == 5'd0) \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (bit\\\\\\\\\\\\\\\_cnt == 3'd7)`):** Memuat paket 8-bit dari `frame\\\\\\\\\\\\\\\_mux` tepat pada siklus ke-1 di awal state pengiriman.
  3. **Shift Left (`bit\\\\\\\\\\\\\\\_done \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (bit\\\\\\\\\\\\\\\_cnt != 3'd0)`):** Menggeser bit ke kiri setiap akhir bit ke-7 hingga bit ke-1 (total **7 kali geser** dalam 1 byte):

     * Jika `state == ST\\\\\\\\\\\\\\\_READ`: menyelipkan bit hasil cuplikan dari kanan (`{shift\\\\\\\\\\\\\\\_reg\\\\\\\\\\\\\\\[6:0], sda\\\\\\\\\\\\\\\_sample}`). Bit lama di indeks `\\\\\\\\\\\\\\\[7]` tertimpa dan hilang secara alami karena tidak dibutuhkan.
     * Selain `ST\\\\\\\\\\\\\\\_READ`: menggeser kiri dengan padding nol (`{shift\\\\\\\\\\\\\\\_reg\\\\\\\\\\\\\\\[6:0], 1'b0}`).
  4. **Retain:** Menahan nilai saat tidak memuat maupun menggeser.
* **Catatan Desain:**

  * Pada akhir bit ke-8 (`bit\\\\\\\\\\\\\\\_cnt == 0`), `shift\\\\\\\\\\\\\\\_reg` berhenti bergeser sehingga 7 bit pertama hasil bacaan tersimpan di `shift\\\\\\\\\\\\\\\_reg\\\\\\\\\\\\\\\[6:0]`, sedangkan bit ke-8 berada di `sda\\\\\\\\\\\\\\\_sample`. Modul 10 (`rx\\\\\\\\\\\\\\\_data`) langsung menangkap `{shift\\\\\\\\\\\\\\\_reg\\\\\\\\\\\\\\\[6:0], sda\\\\\\\\\\\\\\\_sample}` pada akhir `ST\\\\\\\\\\\\\\\_READ` sebelum `shift\\\\\\\\\\\\\\\_reg` mengalami pergeseran kosong di state `ST\\\\\\\\\\\\\\\_READ\\\\\\\\\\\\\\\_NACK` dan `ST\\\\\\\\\\\\\\\_STOP`.

### Modul 8: Bit Counter \& Byte Done (`FC-8A` \& `FC-8B`)

* **`FC-8A: bit\\\\\\\\\\\\\\\_cnt` (*Sequential*):**

  * Dikunci di angka `3'd7` saat `rst == 1` maupun saat berada di 6 state non-transfer (`ST\\\\\\\\\\\\\\\_IDLE`, `ST\\\\\\\\\\\\\\\_START`, `ST\\\\\\\\\\\\\\\_ADDR\\\\\\\\\\\\\\\_ACK`, `ST\\\\\\\\\\\\\\\_WRITE\\\\\\\\\\\\\\\_ACK`, `ST\\\\\\\\\\\\\\\_READ\\\\\\\\\\\\\\\_NACK`, `ST\\\\\\\\\\\\\\\_STOP`).
  * Di dalam `ST\\\\\\\\\\\\\\\_ADDR`, `ST\\\\\\\\\\\\\\\_WRITE`, dan `ST\\\\\\\\\\\\\\\_READ`, nilainya berkurang 1 (`bit\\\\\\\\\\\\\\\_cnt <= bit\\\\\\\\\\\\\\\_cnt - 3'd1`) setiap kali `bit\\\\\\\\\\\\\\\_done \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (bit\\\\\\\\\\\\\\\_cnt != 3'd0)` (menghitung mundur `7 -> 6 -> 5 -> 4 -> 3 -> 2 -> 1 -> 0`).
* **`FC-8B: byte\\\\\\\\\\\\\\\_done` (*Combinational*):**

  * Bernilai `1'b1` tepat selama 1 siklus ketika `bit\\\\\\\\\\\\\\\_done \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (bit\\\\\\\\\\\\\\\_cnt == 3'd0)` (akhir bit ke-8). Menjadi pemicu transisi FSM ke state `ACK`/`NACK` serta pemicu penyimpanan `rx\\\\\\\\\\\\\\\_data`.

### Modul 9: SDA Sampler (`FC-9: sda\\\\\\\\\\\\\\\_sample`)

* **Fungsi:** Register 1-bit yang mencuplik kondisi jalur `sda\\\\\\\\\\\\\\\_sync\\\\\\\\\\\\\\\_1` pada titik waktu paling stabil.
* **Alur Logika:**

  * **Reset (`rst == 1`):** Diatur ke `1'b1` (default NACK agar tidak memicu false-ACK).
  * **Momen Sampling:** Aktif tepat 1 siklus saat berada di salah satu dari 3 state penerima (`ST\\\\\\\\\\\\\\\_ADDR\\\\\\\\\\\\\\\_ACK`, `ST\\\\\\\\\\\\\\\_WRITE\\\\\\\\\\\\\\\_ACK`, `ST\\\\\\\\\\\\\\\_READ`) **DAN** tepat di awal kuarter Q2 (`(q\\\\\\\\\\\\\\\_step == 2'd2) \\\\\\\\\\\\\\\&\\\\\\\\\\\\\\\& (clk\\\\\\\\\\\\\\\_cnt == 5'd0)`).
  * **Retain:** Menahan hasil sampel tersebut selama sisa waktu bit agar stabil dibaca oleh FSM maupun `shift\\\\\\\\\\\\\\\_reg`.

## Bagian 5: Kaidah Dasar Verilog \& Sinkronisasi Antar-Modul

### 5.1 Struktur Modul dan Gaya Penulisan ANSI-Style

* **Delimiters (`module` ... `endmodule`):** Membungkus satu blok rangkaian utuh. Satu file `.v` boleh berisi lebih dari satu modul secara sejajar (tidak bersarang), namun standar industri mewajibkan **1 modul utama = 1 file `.v`** agar hierarki rapi dan mudah di-debug.
* **ANSI-Style Port Declaration (Verilog-2001):** Arah port (`input`, `output`, `inout`), tipe data (`wire`, `reg`), dan lebar bus (`\\\\\\\\\\\\\\\[MSB:LSB]`) ditulis langsung di dalam tanda kurung kepala modul.
* **`wire` vs `reg`:**

  * `wire`: Jalur kabel fisik tanpa memori (*stateless*), wajib digerakkan secara kontinu.
  * `reg`: Variabel yang diisi di dalam blok `always`. Jika diisi di dalam blok ber-*clock*, disintesis menjadi **D-Flip-Flop**; jika di dalam blok kombinasional, disintesis menjadi gerbang logika / MUX.

### 5.2 Blok Prosedural `always` dan Operator Penugasan

|Fitur|Blok Sekuensial|Blok Kombinasional|
|-|-|-|
|**Sintaks Verilog**|`always @(posedge clk\\\\\\\\\\\\\\\_sys)` *(SV: `always\\\\\\\\\\\\\\\_ff`)*|`always @(\\\\\\\\\\\\\\\*)` *(SV: `always\\\\\\\\\\\\\\\_comb`)*|
|**Komponen Fisik**|D-Flip-Flop (Register sinkron)|Gerbang logika \& Multiplexer (MUX)|
|**Operator Penugasan**|**Non-Blocking (`<=`)**|**Blocking (`=`)**|
|**Cara Eksekusi**|Hitung semua sisi kanan saat *rising edge*, lalu perbarui sisi kiri serentak.|Eksekusi berurutan baris demi baris mengikuti aliran sinyal.|
|**Aturan Keamanan**|Mencegah *race condition* antar-register.|Setiap `if` wajib punya pasangan `else` agar tidak membentuk *unintended latch*.|

### 5.3 Pemahaman Timing \& Keterlambatan (Delay) Antar-Modul

* **Kabel Antar-Modul (`wire` / Port) = 0 Delay Clock:** Membagi desain menjadi banyak sub-modul tidak menambah jeda siklus clock. Sebuah sinyal (seperti `clk\\\\\\\\\\\\\\\_cnt` atau `q\\\\\\\\\\\\\\\_step`) yang didistribusikan ke banyak sub-modul akan diterima secara serentak pada siklus clock yang sama.
* **Rantai Register-ke-Register = 1 Clock Latency:** Ketika register di modul A berubah pada detak clock ke-$N$ menggunakan `<=`, register di modul B yang membaca nilai tersebut baru akan ikut berubah pada detak clock ke-$(N+1)$. Perilaku ini normal dan menjaga durasi hitungan tetap presisi (misalnya `clk\\\\\\\\\\\\\\\_cnt` menghitung `0..24` = tepat 25 siklus sebelum `q\\\\\\\\\\\\\\\_step` bertambah).
* **Sinyal Bendera (*Flag*):** Sinyal pemicu transisi seperti `start\\\\\\\\\\\\\\\_pulse`, `bit\\\\\\\\\\\\\\\_done`, dan `byte\\\\\\\\\\\\\\\_done` dirancang secara **kombinasional** agar langsung aktif pada siklus clock yang sama saat syaratnya terpenuhi, tanpa menimbulkan keterlambatan ekstra pada transisi FSM.

