# Managed Mikhmon Hosting — Setup Image & VPS Dokploy

Panduan singkat menyiapkan 3 varian image Mikhmon (`v3`, `v4`, `ros7`) dan node VPS Dokploy gabungan (tunnel + project pribadi + hosting Mikhmon).

## 1. Build 3 Varian Image

Setiap varian memakai kontrak yang sama dari panel JagoTunnel:
- Port container: `80`
- Volume persistent: `/data`
- Env awal: `MIKHMON_USER`, `MIKHMON_PASS`, `MIKHMON_DOMAIN`

Build cepat memakai helper script `build.sh` (secara default `v3` mengarah ke repo resmi `laksa19/mikhmonv3`, sementara `v4` dan `ros7` memakai repo/fork pilihanmu):

```bash
chmod +x ./docker/mikhmon/build.sh

# Build v3 saja (lokal)
REGISTRY=ghcr.io/<akun> ./docker/mikhmon/build.sh

# Build ketiganya dan langsung push ke registry
REGISTRY=ghcr.io/<akun> \
  V4_REPO="https://github.com/<akun>/<repo-mikhmon-v4>.git" \
  ROS7_REPO="https://github.com/<akun>/<repo-mikhmon-ros7>.git" \
  PUSH=1 \
  ./docker/mikhmon/build.sh
```

Atau build manual per varian:

```bash
# Varian v3
docker build -t ghcr.io/<akun>/mikhmon:v3 \
  --build-arg MIKHMON_REPO="https://github.com/laksa19/mikhmonv3.git" \
  --build-arg MIKHMON_REF="master" \
  ./docker/mikhmon

# Varian v4
docker build -t ghcr.io/<akun>/mikhmon:v4 \
  --build-arg MIKHMON_REPO="<repo-mikhmon-v4>" \
  --build-arg MIKHMON_REF="main" \
  ./docker/mikhmon

# Varian ROS v7
docker build -t ghcr.io/<akun>/mikhmon:ros7 \
  --build-arg MIKHMON_REPO="<repo-mikhmon-ros7>" \
  --build-arg MIKHMON_REF="main" \
  ./docker/mikhmon

docker push ghcr.io/<akun>/mikhmon:v3
docker push ghcr.io/<akun>/mikhmon:v4
docker push ghcr.io/<akun>/mikhmon:ros7
```

> **Catatan**: Format file `include/config.php` berbeda antar fork v3/v4/ros7. Verifikasi hasil seeding `MIKHMON_USER`/`MIKHMON_PASS` di `entrypoint.sh` saat membangun tiap varian sebelum dipakai produksi.

## 2. Setup Cloudflare DNS

1. Buat API Token di Cloudflare dengan izin:
   - `Zone` → `DNS` → `Edit` (batasi hanya ke zone domain yang dipakai)
   - `Zone` → `Zone` → `Read`
2. Catat **Zone ID** dari halaman Overview domain di Cloudflare.
3. Masukkan di Panel Admin → **Pengaturan sistem** → **Cloudflare DNS**, lalu klik **Tes koneksi**.
4. Gunakan subdomain dasar khusus (mis. `mikhmon.jagotunnel.id`), **bukan** root domain, agar slug pelanggan tidak bentrok dengan subdomain project pribadimu.

## 3. Setup Node Dokploy (VPS Gabungan)

1. Di Dokploy, buat **Project khusus** bernama `jagotunnel-mikhmon` agar terpisah dari project pribadimu.
2. Buat API key di Dokploy: **Settings → Profile → API/CLI Keys**.
3. Pastikan di VPS ini fitur **`web_domain` (Caddy)** pada server tunnel JagoTunnel **TIDAK diaktifkan**, karena Traefik Dokploy sudah memakai port `80/443`.
4. Di Panel Admin JagoTunnel → **Mikhmon Hosting** → tab **Node Dokploy**:
   - Tambah node, isi URL & API key Dokploy, klik **Ambil** untuk memilih `Environment ID` dari project `jagotunnel-mikhmon`.
   - Biarkan opsi **Cloudflare proxy (orange cloud)** mati agar Traefik menerbitkan SSL Let's Encrypt HTTP-01 otomatis.
   - Atur **Maks. instance** sesuai sisa RAM VPS (mis. sisa 4 GB ÷ 256 MB ≈ `12–14` instance agar tetap lega untuk tunnel dan project pribadi).
5. Masuk ke tab **Varian Image** dan isi tag Docker image untuk `v3`, `v4`, dan `ros7`.
