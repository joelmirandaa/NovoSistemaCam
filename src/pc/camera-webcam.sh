#!/usr/bin/env bash
# Metodo 1: expoe a camera como webcam virtual (v4l2loopback).
# Depois de rodar, a camera aparece como uma webcam em Zoom, Meet, OBS, etc.
#
# Pre-requisitos (uma vez so):
#   sudo apt install -y ffmpeg v4l2loopback-dkms v4l-utils
#   sudo modprobe v4l2loopback card_label="NovoSistemaCam" exclusive_caps=1
#
# Uso:
#   ./camera-webcam.sh [main|sub] [/dev/videoN]
#     main  -> 1280x720 (padrao, melhor para webcam)
#     sub   -> 640x360 (menor latencia / menos CPU)
#   O /dev/videoN e descoberto sozinho se o modulo foi carregado com o card_label acima.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

STREAM="${1:-main}"
DEV="${2:-}"

cam_need ffmpeg || exit 1

# Acha o dispositivo v4l2loopback pelo rotulo, se nao foi informado.
if [ -z "$DEV" ] && command -v v4l2-ctl >/dev/null; then
  DEV=$(v4l2-ctl --list-devices 2>/dev/null \
        | awk '/NovoSistemaCam/{getline; gsub(/^[ \t]+/,""); print; exit}')
fi

if [ -z "$DEV" ] || [ ! -e "$DEV" ]; then
  echo "Nao encontrei o dispositivo de webcam virtual." >&2
  echo "Carregue o modulo e tente de novo:" >&2
  echo '  sudo modprobe v4l2loopback card_label="NovoSistemaCam" exclusive_caps=1' >&2
  echo "Ou passe o device na mao, ex:  ./camera-webcam.sh $STREAM /dev/video10" >&2
  exit 1
fi

IP=$(cam_find_ip) || { echo "Camera nao encontrada na rede. Ela esta ligada?" >&2; exit 1; }
URL=$(cam_rtsp_url "$IP" "$STREAM")

echo "Camera em $IP. Enviando $URL para $DEV."
echo "Agora e so escolher 'NovoSistemaCam' como camera no app (Zoom/Meet/OBS). Ctrl+C para parar."

# UDP (unico transporte que esta camera aceita) + flags de baixa latencia.
exec ffmpeg -hide_banner -loglevel warning \
  -rtsp_transport udp -fflags nobuffer -flags low_delay \
  -i "$URL" \
  -vf format=yuv420p \
  -f v4l2 "$DEV"
