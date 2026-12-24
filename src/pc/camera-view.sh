#!/usr/bin/env bash
# Visualizador de baixa latência da câmera Yoosee (garagem).
# Acha a câmera pelo MAC (o IP muda via DHCP) e abre no mpv em modo low-latency.
#
# Uso:
#   ./camera-view.sh         -> substream 640x360 (menor latência) [padrão]
#   ./camera-view.sh main    -> stream principal 1280x720
set -euo pipefail

# ------- configuração -------
MAC="c0:4b:24:f4:28:b5"     # MAC da câmera (não muda)
SUBNET="192.168.1"          # sua faixa de rede
# ----------------------------

STREAM="${1:-sub}"
case "$STREAM" in
  main) SPATH="onvif1"; LABEL="720p" ;;
  sub|*) SPATH="onvif2"; LABEL="360p low-latency" ;;
esac

find_ip() {
  ip neigh | awk -v m="$MAC" 'tolower($0) ~ tolower(m){print $1; exit}'
}

IP="$(find_ip || true)"
if [ -z "${IP:-}" ]; then
  echo ">> Procurando a câmera na rede (MAC $MAC)..."
  for i in $(seq 1 254); do ping -c1 -W1 "$SUBNET.$i" >/dev/null 2>&1 & done
  wait
  IP="$(find_ip || true)"
fi

if [ -z "${IP:-}" ]; then
  echo "!! Não achei a câmera. Ela está ligada e conectada no Wi-Fi?" >&2
  exit 1
fi

if ! command -v mpv >/dev/null; then
  echo "!! O mpv não está instalado. Rode:  sudo apt install -y mpv" >&2
  exit 1
fi

URL="rtsp://$IP:554/$SPATH"
echo ">> Câmera em $IP — abrindo $URL ($LABEL)"
exec mpv \
  --profile=low-latency \
  --rtsp-transport=udp \
  --no-cache \
  --untimed \
  --no-border \
  --keep-open=no \
  --title="Câmera Garagem — $LABEL" \
  "$URL"
