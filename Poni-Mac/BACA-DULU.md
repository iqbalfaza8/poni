# Poni untuk Mac

Butuh macOS 13 (Ventura) atau lebih baru, chip Apple maupun Intel.

## Memasang

1. Salin `Poni-Mac.zip` ke MacBook, lalu klik dua kali untuk membukanya.
2. Buka aplikasi **Terminal**.
3. Ketik `bash ` (dengan spasi), seret berkas `pasang.sh` ke jendela Terminal, lalu tekan Return.
4. Bila muncul jendela "command line developer tools", klik **Install**, tunggu selesai, lalu ulangi langkah 3.

Poni terpasang di `~/Applications/Poni.app` dan langsung terbuka.
Bila perakitan gagal, berkas `poni-log.txt` muncul di Desktop. Kirim isinya ke Claude.

## Memakai

- Sorot untuk mengintip, klik untuk membuka, klik di luar atau tekan Esc untuk melipat.
- `Control+Option+N` membuka dari mana saja. `Control+Tab` berpindah tab.
- Klik kanan notch, atau ikon sepasang mata di bilah menu, untuk menu dan Keluar.
- Izin "mengontrol Music/Spotify" diminta saat pertama kali ada lagu. Tanpa izin itu, hanya tab Musik yang kosong.

Data tersimpan di `~/Library/Application Support/Poni/poni.json`, dan bisa disinkronkan dengan perangkat lain lewat Pengaturan > Sinkron antarperangkat.

## Menghapus

Keluar dari Poni, lalu hapus `~/Applications/Poni.app` dan folder data di atas.

Font: Hanken Grotesk, lisensi SIL OFL 1.1 (`Resources/OFL.txt`).
