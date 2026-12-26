#!/usr/bin/env bash
# Visualizador de baixa latencia da camera. Acha a camera pelo MAC (o IP muda via
# DHCP) e abre no mpv em modo low-latency.
#
# Uso:
#   ./camera-view.sh         -> substream 360p (menor latencia) [padrao]
#   ./camera-view.sh main    -> stream principal 720p
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

STREAM="${1:-sub}"
case "$STREAM" in
  main) LABEL="720p" ;;
  *)    LABEL="360p low-latency" ;;
esac

cam_need mpv || { echo "Instale com: sudo apt install -y mpv" >&2; exit 1; }

IP=$(cam_find_ip) || { echo "Nao achei a camera. Ela esta ligada e no Wi-Fi?" >&2; exit 1; }
URL=$(cam_rtsp_url "$IP" "$STREAM")

echo ">> Camera em $IP, abrindo $URL ($LABEL)"
exec mpv \
  --profile=low-latency \
  --rtsp-transport=udp \
  --no-cache \
  --untimed \
  --no-border \
  --keep-open=no \
  --title="Camera Garagem $LABEL" \
  "$URL"
