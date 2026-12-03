# kasm-live-browser

Quick setup: **Google Chrome di dalam KasmVNC (Docker)** yang bisa diakses lewat **IP Tailscale**, plus **CDP (Chrome DevTools Protocol)** siap pakai untuk agent automation (Playwright / Puppeteer).

## Yang didapat

| Akses | Alamat | Keterangan |
|---|---|---|
| UI browser (remote desktop) | `https://<TAILSCALE_IP>:6901` | KasmVNC web client, password dari `VNC_PW`, self-signed cert |
| CDP untuk agent | `http://<TAILSCALE_IP>:9223` | Chrome DevTools Protocol, forward ke Chrome `9222` di dalam container |

## Instalasi cepat
```bash
curl -fsSL https://get.docker.com | sh
```

```bash
git clone https://github.com/0xWanz/kasm-live-browser.git
cd kasm-live-browser
```
```bash
VNC_PW=12345678 ./setup.sh
```

Script otomatis:
1. Deteksi IP Tailscale (`tailscale ip -4`), fallback ke IP utama host.
2. Build image `kasm-live:latest` — base `kasmweb/chromium:1.16.1` + `google-chrome-stable`.
3. Jalankan container `live-browser` dengan restart `always`, bind hanya ke IP Tailscale, volume persisten untuk profile & ekstensi.
4. Verifikasi port `6901` siap.

## Akses agent via CDP

CDP diekspos di `9223` (TCP forwarder `fwd.py` men-forward `9223 → 9222` Chrome). Contoh Playwright:

```js
const { chromium } = require('playwright');
const browser = await chromium.connectOverCDP('http://100.x.y.z:9223');
const context = browser.contexts()[0];
const page = context.pages()[0] || await context.newPage();
await page.goto('https://example.com');
```

Puppeteer:

```js
const browser = await puppeteer.connect({ browserURL: 'http://100.x.y.z:9223' });
```

Catatan: Chrome DevTools modern hanya menerima `Host` berupa `localhost` atau **IP address** — karena akses memakai IP Tailscale (bukan domain), koneksi langsung berjalan tanpa trik tambahan.

## Memasang ekstensi Chrome

Ekstensi di-auto-load saat Chrome start:

```bash
# 1. taruh folder ekstensi di volume
docker cp ./ekstensi-ku live-browser:/home/kasm-user/extensions/ekstensi-ku
# 2. restart
docker restart live-browser
```

Semua folder di `/home/kasm-user/extensions/*/` yang punya `manifest.json` dimuat dengan `--load-extension`.

## Konfigurasi (env var)

| Var | Default | Fungsi |
|---|---|---|
| `VNC_PW` | `changeme123` | Password login KasmVNC |
| `NAME` | `live-browser` | Nama container |
| `IMAGE_TAG` | `kasm-live:latest` | Tag image hasil build |
| `VNC_RESOLUTION` | `1280x720` | Resolusi desktop awal |

## Struktur

```
kasm-live-browser/
├── setup.sh              # entrypoint: build + run + verify
├── Dockerfile            # kasmweb/chromium + google-chrome-stable
├── files/
│   ├── fwd.py            # TCP forwarder 9223 → 9222 (CDP)
│   └── chromium-browser  # wrapper: start Chrome + remote debugging + ekstensi
└── README.md
```

## Keamanan

- Port hanya bind ke IP Tailscale, jadi hanya reachable dari jaringan Tailscale-mu.
- Selalu ganti `VNC_PW` default sebelum dipakai.
- `9223` = kontrol penuh atas browser — jangan expose ke internet.
