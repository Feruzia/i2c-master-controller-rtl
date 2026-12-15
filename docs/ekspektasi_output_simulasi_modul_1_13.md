# Ekspektasi Output Simulasi RTL (Modul 1 – Modul 13) v1

## Modul 1: Trigger Edge Detector (`trigger\_edge\_detector.v`)

* **`t = 0 ns` s.d. `200 ns` (`rst = 1`):** `start\_d = 0` dan `start\_pulse = 0`.
* **`t = 300 ns` (`start` naik ke `1` pada *falling edge*):** `start\_pulse` langsung naik menjadi `1` secara kombinasional karena `start\_d` masih bernilai `0`.
* **`t = 350 ns` (*rising edge* pertama setelah `start = 1`):** `start\_d` menjadi `1`, sehingga `start\_pulse` turun kembali ke `0` dan tetap `0` meskipun `start` masih ditahan tinggi hingga `t = 700 ns`.
* **`t = 900 ns` s.d. `950 ns` (pulsa pemicu kedua):** `start\_pulse` aktif kembali tepat selama setengah siklus pertama (`1`) lalu turun ke `0` pada *rising edge* `t = 950 ns`.
* **`t = 1450 ns` (`rst = 1` saat `start = 1`):** `start\_d` dipaksa reset ke `0` pada *rising edge* `clk\_sys`.

## Modul 2: Two-Stage Input Synchronizer (`input\_sync\_2ff.v`)

* **`t = 0 ns` s.d. `200 ns` (`rst = 1`):** `sda\_sync\_0 = 1` dan `sda\_sync\_1 = 1` (kondisi *idle-high* I2C) meskipun `sda\_in = 0`.
* **`t = 420 ns` (`sda\_in` turun ke `0` secara asinkron):**

  * Pada *rising edge* `t = 450 ns`: `sda\_sync\_0` berubah menjadi `0`, sementara `sda\_sync\_1` tetap `1`.
  * Pada *rising edge* `t = 550 ns`: `sda\_sync\_1` berubah menjadi `0` (latensi sinkronisasi tepat 2 siklus clock).
* **`t = 830 ns` (`sda\_in` naik ke `1` secara asinkron):**

  * Pada *rising edge* `t = 850 ns`: `sda\_sync\_0` menjadi `1`.
  * Pada *rising edge* `t = 950 ns`: `sda\_sync\_1` menjadi `1`.
* **`t = 1450 ns` (`rst = 1` saat `sda\_in = 0`):** `sda\_sync\_0` dan `sda\_sync\_1` kembali di-reset ke `1`.

## Modul 3: Transaction Input Latch Register (`tx\_input\_latch.v`)

* **`t = 0 ns` s.d. `400 ns` (`rst = 1` dan `ST\_IDLE`):** `addr\_reg = 7'h00`, `rw\_reg = 1'b0`, `tx\_data\_reg = 8'h00` meskipun jalur input host sudah diberi nilai `(0x50, 0, 0xA5)`.
* **`t = 450 ns` (*rising edge* saat `state == ST\_START`, `q\_step == 2'd0`, `clk\_cnt == 5'd0`):** Register mengunci nilai masukan menjadi `addr\_reg = 7'h50`, `rw\_reg = 1'b0`, `tx\_data\_reg = 8'hA5`.
* **`t = 500 ns` s.d. `900 ns` (`clk\_cnt = 1` dan `ST\_ADDR`):** Perubahan masukan host ke `(0x68, 1, 0x3C)` diabaikan; register tetap menahan `(0x50, 0, 0xA5)`.
* **`t = 950 ns` (transaksi baru di `ST\_START`, `q\_step = 0`, `clk\_cnt = 0`):** Register diperbarui mengunci nilai baru `(0x68, 1, 0x3C)`.
* **`t = 1050 ns` (`rst = 1`):** Seluruh register kembali ke `0`.

## Modul 4: Bit-Rate \& Quarter-Phase Counter (`baud\_quarter\_cnt.v`)

* **`t = 0 ns` s.d. `400 ns` (`rst = 1` maupun `state == ST\_IDLE`):** `timer\_en = 0`, `clk\_cnt = 5'd0`, `q\_step = 2'd0`, dan `bit\_done = 0`.
* **`t = 400 ns` (`state` keluar dari `ST\_IDLE` ke `ST\_START`):** `timer\_en` langsung bernilai `1` secara kombinasional.
* **Siklus pencacahan kuartal (`25` siklus clock = `2.500 ns` per kuartal):**

  * `clk\_cnt` mencacah naik `0` hingga `24` pada setiap *rising edge* `clk\_sys`.
  * Setiap kali `clk\_cnt == 5'd24` tercapai, pada *rising edge* berikutnya `clk\_cnt` kembali ke `5'd0` dan `q\_step` bertambah `+1` (`0 -> 1 -> 2 -> 3`).
* **Akhir 1 periode bit I2C (`100` siklus clock = `10.000 ns` = `100 kHz`):**

  * Ketika `q\_step == 2'd3` dan `clk\_cnt == 5'd24` bersamaan, sinyal `bit\_done` naik menjadi `1` selama 1 siklus clock.
  * Pada *rising edge* berikutnya, `clk\_cnt` kembali ke `5'd0`, `q\_step` *wrap-around* kembali ke `2'd0`, dan `bit\_done` kembali ke `0`.
* **Saat `state` kembali ke `ST\_IDLE` atau `rst = 1`:** `timer\_en` turun ke `0`, sementara `clk\_cnt` dan `q\_step` langsung di-reset ke `0` pada *rising edge* berikutnya.

## Modul 5: Main Control Finite State Machine (`i2c\_ctrl\_fsm.v`)

* **Kondisi Reset (`rst = 1`):** `state` langsung kembali ke `ST\_IDLE` (`4'd0`).
* **Transisi `ST\_IDLE` (`4'd0`) -> `ST\_START` (`4'd1`):**

  * Bertahan di `ST\_IDLE` selama `!(start\_pulse \&\& sda\_sync\_1)` (termasuk saat `start\_pulse = 1` tetapi bus sibuk `sda\_sync\_1 = 0`).
  * Berpindah ke `ST\_START` pada *rising edge* `clk\_sys` ketika `start\_pulse == 1` dan `sda\_sync\_1 == 1`.
* **Transisi `ST\_START` (`4'd1`) -> `ST\_ADDR` (`4'd2`) -> `ST\_ADDR\_ACK` (`4'd3`):**

  * Bertahan di `ST\_START` selama `!bit\_done`, lalu masuk `ST\_ADDR` saat `bit\_done == 1`.
  * Bertahan di `ST\_ADDR` selama `!byte\_done`, lalu masuk `ST\_ADDR\_ACK` saat `byte\_done == 1`.
* **Pencabangan dari `ST\_ADDR\_ACK` (`4'd3`) saat `bit\_done == 1`:**

  * Jika `sda\_sample == 1` (NACK): langsung melompat ke `ST\_STOP` (`4'd8`).
  * Jika `sda\_sample == 0` (ACK) dan `rw\_reg == 0`: melompat ke `ST\_WRITE` (`4'd4`).
  * Jika `sda\_sample == 0` (ACK) dan `rw\_reg == 1`: melompat ke `ST\_READ` (`4'd6`).
* **Jalur Write (`ST\_WRITE` -> `ST\_WRITE\_ACK` -> `ST\_STOP`):**

  * Dari `ST\_WRITE` (`4'd4`) masuk `ST\_WRITE\_ACK` (`4'd5`) saat `byte\_done == 1`.
  * Dari `ST\_WRITE\_ACK` (`4'd5`) masuk `ST\_STOP` (`4'd8`) saat `bit\_done == 1` (baik saat menerima ACK maupun NACK dari slave setelah 1 byte tulis selesai).
* **Jalur Read (`ST\_READ` -> `ST\_READ\_NACK` -> `ST\_STOP`):**

  * Dari `ST\_READ` (`4'd6`) masuk `ST\_READ\_NACK` (`4'd7`) saat `byte\_done == 1`.
  * Dari `ST\_READ\_NACK` (`4'd7`) masuk `ST\_STOP` (`4'd8`) saat `bit\_done == 1`.
* **Penyelesaian Transaksi (`ST\_STOP` -> `ST\_IDLE`):**

  * Bertahan di `ST\_STOP` (`4'd8`) selama `!bit\_done`, lalu kembali ke `ST\_IDLE` (`4'd0`) saat `bit\_done == 1`.

## Modul 6: Transmit Byte Frame Multiplexer (`tx\_frame\_mux.v`)

* **Saat `state == ST\_ADDR` (`4'd2`):** Keluaran `frame\_mux` langsung memancarkan penggabungan 8-bit `{addr\_reg\[6:0], rw\_reg}` secara kombinasional tanpa menunggu *rising edge* clock (contoh: `addr\_reg = 7'h50` dan `rw\_reg = 1'b0` menghasilkan `8'hA0`; jika `rw\_reg = 1'b1` menghasilkan `8'hA1`).
* **Saat `state == ST\_WRITE` (`4'd4`):** Keluaran `frame\_mux` langsung memancarkan `tx\_data\_reg\[7:0]` (contoh: `8'h3C`).
* **Saat `state` bernilai selain `ST\_ADDR` dan `ST\_WRITE` (`ST\_IDLE`, `ST\_START`, `ST\_ADDR\_ACK`, `ST\_WRITE\_ACK`, `ST\_READ`, `ST\_READ\_NACK`, `ST\_STOP`):** Keluaran `frame\_mux` selalu bernilai `8'h00`.

## Modul 7: Bidirectional Data Shift Register (`bidir\_shift\_reg.v`)

* **Kondisi Reset (`rst = 1`):** Pada *rising edge* `clk\_sys`, `shift\_reg` diinisialisasi ke `8'd0` (`8'h00`).
* **Pemuatan Paralel (*Parallel Load*):**

  * Terjadi pada *rising edge* `clk\_sys` tepat ketika `((state == ST\_ADDR) || (state == ST\_WRITE)) \&\& (q\_step == 2'd0) \&\& (clk\_cnt == 5'd0) \&\& (bit\_cnt == 3'd7)`.
  * `shift\_reg` memuat nilai 8-bit dari `frame\_mux` (misal `8'hA0` saat `ST\_ADDR`).
* **Mode Geser Keluar (*Shift-Left Transmit*) pada `ST\_ADDR` dan `ST\_WRITE`:**

  * Ketika `bit\_done == 1` dan `bit\_cnt != 3'd7` (indeks bit `6` turun ke `0`), pada *rising edge* `clk\_sys` nilai `shift\_reg` bergeser ke kiri 1 bit (`shift\_reg <= shift\_reg << 1`), sehingga bit MSB berikutnya siap dipancarkan pada `shift\_reg\[7]`.
  * Pada bit terakhir (`bit\_cnt == 3'd7` saat `bit\_done == 1`), tidak terjadi pergeseran tambahan agar transisi ke state berikutnya tetap bersih.
* **Mode Geser Masuk (*Shift-Left Receive*) pada `ST\_READ`:**

  * Ketika `bit\_done == 1` dan `bit\_cnt != 3'd7`, pada *rising edge* `clk\_sys` nilai `shift\_reg` bergeser ke kiri dengan memasukkan bit hasil sampling SDA di posisi LSB (`shift\_reg <= {shift\_reg\[6:0], sda\_sample}`).
* **Kondisi Tahan (*Hold*):** Di luar kondisi reset, muat paralel, dan pulsa `bit\_done` pada indeks bit `6..0`, `shift\_reg` mempertahankan nilainya (`shift\_reg <= shift\_reg`).

## Modul 8: Bit Index \& Byte Completion Counter (`bit\_byte\_cnt.v`)

* **Kondisi Reset (`rst = 1`):** Pada *rising edge* `clk\_sys`, `bit\_cnt` diinisialisasi ke nilai MSB awal `3'd7`, sementara `byte\_done` bernilai `0`.
* **Saat di Luar State Transfer Data/Alamat (`state` bukan `ST\_ADDR`, `ST\_WRITE`, maupun `ST\_READ`):**

  * Pada setiap *rising edge* `clk\_sys`, `bit\_cnt` selalu dipaksa kembali ke `3'd7` agar siap memulai transfer byte berikutnya dari bit paling signifikan (MSB).
* **Pencacahan Mundur Bit (`7 -> 6 -> 5 -> 4 -> 3 -> 2 -> 1 -> 0`) di `ST\_ADDR`, `ST\_WRITE`, atau `ST\_READ`:**

  * Selama `bit\_done == 0`, `bit\_cnt` mempertahankan nilainya.
  * Setiap kali `bit\_done == 1` dan `bit\_cnt != 3'd0`, pada *rising edge* `clk\_sys` nilai `bit\_cnt` berkurang `-1` (`bit\_cnt <= bit\_cnt - 3'd1`).
* **Penanda Akhir Byte (`byte\_done`):**

  * Sinyal `byte\_done` aktif tinggi (`1`) secara kombinasional tepat ketika bit ke-8 (LSB) selesai diproses (`(bit\_cnt == 3'd0) \&\& bit\_done`).
  * Pada *rising edge* berikutnya setelah `byte\_done == 1`, karena `bit\_cnt == 3'd0` tidak memenuhi syarat pengurangan (`bit\_cnt != 3'd0`), `bit\_cnt` tertahan di `3'd0` hingga state berpindah ke fase ACK/NACK (`ST\_ADDR\_ACK`, `ST\_WRITE\_ACK`, atau `ST\_READ\_NACK`) yang mengembalikannya ke `3'd7`.

## Modul 9: Mid-SCL Bus Sampler (`sda\_sampler.v`)

* **Kondisi Reset (`rst = 1`):** Pada *rising edge* `clk\_sys`, `sda\_sample` diinisialisasi ke nilai default NACK/idle `1'b1` meskipun `sda\_sync\_1 = 0`.
* **Titik Pencuplikan Tepat Tengah SCL Tinggi (`q\_step == 2'd2` dan `clk\_cnt == 5'd0`):**

  * Hanya aktif pada state `ST\_ADDR\_ACK` (`4'd3`), `ST\_WRITE\_ACK` (`4'd5`), atau `ST\_READ` (`4'd6`).
  * Pada *rising edge* `clk\_sys` saat kondisi tersebut terpenuhi, `sda\_sample` menangkap nilai `sda\_sync\_1` (misal `0` untuk ACK atau bit data rendah, dan `1` untuk NACK atau bit data tinggi).
* **Kondisi Tahan (*Hold*):**

  * Perubahan nilai `sda\_sync\_1` pada kuartal lain (`q\_step != 2'd2`), pada `clk\_cnt != 5'd0`, maupun pada state lain (seperti `ST\_ADDR`, `ST\_WRITE`, atau `ST\_STOP`) diabaikan sepenuhnya; register `sda\_sample` mempertahankan nilai sampel sebelumnya hingga titik tengah SCL tinggi berikutnya.

## Modul 10: Received Data Latch Register (`rx\_data\_latch.v`)

* **Kondisi Reset (`rst = 1`):** Pada *rising edge* `clk\_sys`, keluaran `rx\_data` diinisialisasi ke `8'd0` (`8'h00`).
* **Penguncian Byte Hasil Bacaan (`(state == ST\_READ) \&\& byte\_done`):**

  * Pada *rising edge* `clk\_sys` tepat di akhir bit ke-8 fase baca, `rx\_data` langsung menggabungkan 7 bit teratas dari `shift\_reg\[6:0]` dengan bit LSB ke-8 dari `sda\_sample` (`rx\_data <= {shift\_reg\[6:0], sda\_sample}`).
  * Contoh: jika `shift\_reg\[6:0] = 7'b101\_0011` dan `sda\_sample = 1'b0`, maka `rx\_data` terkunci menjadi `8'b1010\_0110` (`8'hA6`).
* **Kondisi Tahan (*Hold*):**

  * Di luar kondisi `(state == ST\_READ) \&\& byte\_done` (misalnya saat `byte\_done == 1` di `ST\_ADDR` maupun `ST\_WRITE`, atau saat `shift\_reg` berubah selama transaksi baru), `rx\_data` mempertahankan nilai byte terakhir yang dibaca hingga transaksi baca berikutnya selesai atau sistem di-reset.

## Modul 11: Host Status Flag Registers (`host\_status\_flags.v`)

* **Sinyal `busy` (FC-11A, Kombinasional):**

  * Bernilai `0` secara instan ketika `state == ST\_IDLE` (`4'd0`).
  * Bernilai `1` secara instan sepanjang seluruh state aktif transaksi (`ST\_START` hingga `ST\_STOP`).
* **Sinyal `ack\_error` (FC-11B, Sekuensial):**

  * **Reset (`rst = 1`) atau Transaksi Baru (`state == ST\_START`):** Pada *rising edge* `clk\_sys`, `ack\_error` dibersihkan kembali menjadi `1'b0`.
  * **Deteksi NACK:** Pada *rising edge* `clk\_sys` tepat ketika `((state == ST\_ADDR\_ACK) || (state == ST\_WRITE\_ACK)) \&\& bit\_done \&\& sda\_sample`, `ack\_error` naik menjadi `1'b1`.
  * **Kondisi Tahan (*Sticky Flag*):** Jika `sda\_sample == 0` (ACK diterima), atau setelah transaksi selesai hingga `ST\_IDLE`, nilai `ack\_error` tetap bertahan (`1'b1` jika sempat terjadi NACK) agar dapat dibaca oleh host hingga transaksi berikutnya dimulai (`ST\_START`) atau sistem di-reset.
* **Sinyal `done` (FC-11C, Sekuensial):**

  * **Reset (`rst = 1`):** `done <= 1'b0`.
  * **Strobe Selesai Transaksi:** Pada *rising edge* `clk\_sys` tepat ketika `(state == ST\_STOP) \&\& bit\_done`, `done` naik menjadi `1'b1` selama tepat **1 siklus clock**, lalu otomatis turun kembali ke `1'b0` pada *rising edge* berikutnya karena kondisi `(state == ST\_STOP) \&\& bit\_done` tidak lagi terpenuhi.

## Modul 12: SCL Open-Drain Output Enable Generator (`scl\_oe\_gen.v`)

* **Logika *Open-Drain* (`scl\_oe = 1` menarik SCL ke `0`/LOW; `scl\_oe = 0` melepas SCL ke `1`/HIGH via <i>pull-up</i>):**
* **Saat `state == ST\_IDLE` (`4'd0`):**

  * Keluaran `scl\_oe = 1'b0` pada seluruh nilai `q\_step` (`0..3`), sehingga jalur SCL dilepas tinggi (*bus idle*).
* **Saat `state == ST\_START` (`4'd1`):**

  * Keluaran `scl\_oe = (q\_step == 2'd3)`. Jalur SCL dilepas tinggi (`0`) selama kuartal `0, 1, 2` agar kondisi START (transisi SDA turun saat SCL tinggi) terpenuhi, lalu ditarik rendah (`1`) pada kuartal `3` sebagai persiapan bit pertama.
* **Saat `state == ST\_STOP` (`4'd8`):**

  * Keluaran `scl\_oe = (q\_step == 2'd0)`. Jalur SCL ditarik rendah (`1`) pada kuartal `0`, lalu dilepas tinggi (`0`) pada kuartal `1, 2, 3` agar kondisi STOP (transisi SDA naik saat SCL tinggi) terpenuhi.
* **Saat State Transfer Data/Alamat/ACK (`ST\_ADDR`, `ST\_ADDR\_ACK`, `ST\_WRITE`, `ST\_WRITE\_ACK`, `ST\_READ`, `ST\_READ\_NACK`):**

  * Keluaran `scl\_oe = (q\_step == 2'd0) || (q\_step == 2'd3)`.
  * Pola `q\_step` (`0 -> 1 -> 2 -> 3`) menghasilkan pola `scl\_oe` = `1 -> 0 -> 0 -> 1`, yang berarti pada bus fisik jalur SCL berosilasi dengan siklus kerja (*duty cycle*) simetris 50%: **LOW (`q\_step = 0`) -> HIGH (`q\_step = 1, 2`) -> LOW (`q\_step = 3`)**.

## Modul 13: SDA Open-Drain Output Enable Generator (`sda\_oe\_gen.v`)

* **Logika *Open-Drain* (`sda\_oe = 1` menarik SDA ke `0`/LOW; `sda\_oe = 0` melepas SDA ke `1`/HIGH via <i>pull-up</i> atau melepaskan kendali jalur ke <i>slave</i>):**
* **Saat `state == ST\_START` (`4'd1`):**

  * Keluaran `sda\_oe = (q\_step != 2'd0)`.
  * Pada `q\_step = 0`, `sda\_oe = 0` (`SDA\_bus = 1` saat `SCL\_bus = 1`). Kemudian pada `q\_step = 1, 2, 3`, `sda\_oe = 1` (`SDA\_bus = 0` saat `SCL\_bus = 1` di kuartal `1` dan `2`), menciptakan transisi turun SDA ketika SCL tinggi (*START condition*).
* **Saat `state == ST\_ADDR` (`4'd2`) atau `state == ST\_WRITE` (`4'd4`):**

  * Keluaran `sda\_oe = \~shift\_reg\[7]`.
  * Jika bit MSB `shift\_reg\[7] == 1`, maka `sda\_oe = 0` (jalur SDA dilepas ke `1`/HIGH).
  * Jika bit MSB `shift\_reg\[7] == 0`, maka `sda\_oe = 1` (jalur SDA ditarik ke `0`/LOW).
* **Saat `state == ST\_STOP` (`4'd8`):**

  * Keluaran `sda\_oe = (q\_step != 2'd3)`.
  * Pada `q\_step = 0, 1, 2`, `sda\_oe = 1` (`SDA\_bus = 0`). Kemudian pada `q\_step = 3`, `sda\_oe = 0` (`SDA\_bus = 1` saat `SCL\_bus = 1` yang sudah tinggi sejak `q\_step = 1`), menciptakan transisi naik SDA ketika SCL tinggi (*STOP condition*).
* **Saat State Lain (`ST\_IDLE`, `ST\_ADDR\_ACK`, `ST\_WRITE\_ACK`, `ST\_READ`, `ST\_READ\_NACK`):**

  * Keluaran `sda\_oe = 1'b0`. Jalur SDA dilepas sepenuhnya oleh *master* (menjadi `1`/HIGH saat *idle* atau saat mengirimkan **NACK** akhir pada `ST\_READ\_NACK`, serta memberikan kendali penuh kepada *slave* untuk menggerakkan SDA saat fase **ACK** maupun **READ**).

