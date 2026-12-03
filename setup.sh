#!/usr/bin/env bash
# setup.sh — quick setup Chrome + KasmVNC (live-browser) yang bisa diakses
# lewat IP Tailscale, plus CDP (port 9223) untuk akses agent.
#
# Pakai:
#   VNC_PW=passwordku ./setup.sh          # password KasmVNC (default: changeme123)
#   IMAGE_TAG=kasm-live:latest ./setup.sh # tag image hasil build
#
# Hasil setelah selesai:
#   https://<TAILSCALE_IP>:6901  -> desktop browser via KasmVNC (self-signed cert)
#   http://<TAILSCALE_IP>:9223   -> Chrome DevTools Protocol (CDP) untuk agent
#
# Sekali jalan, idempotent: container lama dengan nama sama dihapus dulu.
set -euo pipefail

cd "$(dirname "$0")"

NAME="${NAME:-live-browser}"
IMAGE_TAG="${IMAGE_TAG:-kasm-live:latest}"
VNC_PW="${VNC_PW:-changeme123}"

# --- 0. cek dependensi host ---
command -v docker >/dev/null || { echo "ERROR: docker tidak ada. Install dulu: curl -fsSL https://get.docker.com | sh" >&2; exit 1; }

# --- 1. deteksi IP Tailscale ---
if command -v tailscale >/dev/null; then
  TS_IP="$(tailscale ip -4 2>/dev/null || true)"
fi
TS_IP="${TS_IP:-$(hostname -I 2>/dev/null | awk '{print $1}')}"
TS_IP="${TS_IP:-0.0.0.0}"
echo "== IP bind : $TS_IP  (0.0.0.0 = semua interface)"

# --- 2. build image (KasmVNC + Google Chrome + wrapper CDP) ---
echo "== build image $IMAGE_TAG"
docker build -t "$IMAGE_TAG" .

# --- 3. jalankan container ---
echo "== jalankan container $NAME"
docker rm -f "$NAME" 2>/dev/null || true
docker run -d \
  --name "$NAME" \
  --restart always \
  --shm-size=1g \
  -e VNC_PW="$VNC_PW" \
  -e VNC_RESOLUTION=1280x720 \
  -e NO_VNC_PORT=6901 \
  -e VNC_PORT=5901 \
  -p "$TS_IP:6901:6901" \
  -p "$TS_IP:9223:9223" \
  -v "$NAME-profiles":/home/kasm-user/profiles \
  -v "$NAME-extensions":/home/kasm-user/extensions \
  "$IMAGE_TAG" --start-maximized

# --- 4. tunggu siap & verifikasi ---
echo "== menunggu service siap"
for i in $(seq 1 60); do
  if docker exec "$NAME" sh -c 'ss -tln 2>/dev/null | grep -q ":6901"'; then
    break
  fi
  sleep 2
done

echo
echo "=== SELESAI ==="
echo "  KasmVNC (UI browser) : https://$TS_IP:6901   (password: \$VNC_PW, terima self-signed cert)"
echo "  CDP untuk agent      : http://$TS_IP:9223"
echo
echo "  Contoh akses CDP dari agent (Node.js):"
echo "    const pw = require('playwright');"
echo "    const browser = await pw.chromium.connectOverCDP('http://$TS_IP:9223');"
echo
echo "  Pasang ekstensi: taruh folder ekstensi di volume '$NAME-extensions' lalu restart container."
echo "  Ganti password  : VNC_PW=passwordbaru ./setup.sh"
