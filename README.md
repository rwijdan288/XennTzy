# Xenntzy Website Egg (All-in-One)

## Cara Pakai Tanpa Bolak-Balik VPS (Direkomendasikan)
1. Buat repository GitHub baru di akun `xenntzy` (misalnya `website-runtime`), lalu upload semua isi folder ini (termasuk folder `.github/workflows/publish.yml`).
2. Tunggu GitHub Actions selesai build (otomatis mempublikasikan `ghcr.io/xenntzy/website-runtime:latest`).
3. Di GitHub → **Packages** → pilih `website-runtime` → **Package settings** → ubah visibility ke **Public**.
4. Di panel Pterodactyl mana pun (termasuk panel baru), cukup import `egg-website-xenntzy.json` di **Admin Panel → Nests**. Tidak perlu SSH/build di VPS lagi.

## Opsi Build Lokal di VPS
Jika ingin langsung pakai tanpa GitHub dulu:
```bash
bash build.sh
```
Lalu di tab Startup pilih image `~xenntzy/website-runtime:latest`.

## Fitur
- Startup command: `/start.sh`
- Nginx + PHP 8.2 + Node.js 20 + npm dalam 1 server
- Cloudflare Tunnel otomatis jalan diam-diam di background saat `CLOUDFLARE_TUNNEL_TOKEN` diisi (log tidak muncul di Console; ketik `tunnel-log` jika perlu cek)
- Console interaktif langsung di `/home/container` (`ls`, `npm install`, `npm start`, `reload`, `logs`)
