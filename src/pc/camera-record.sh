#!/usr/bin/env bash
# Metodo 2: grava o stream da camera no PC, em blocos (NVR simples).
#
# Os blocos vao para recordings/novos com nome por data e hora. Sem recodificar
# o video (leve); o audio vira AAC para caber no mp4. Rode em paralelo o
# camera-retention.sh para apagar os mais antigos quando o disco encher.
#
# Uso:
#   ./camera-record.sh [main|sub]
# Variaveis:
#   REC_DIR                pasta base das gravacoes (padrao: ../../recordings)
#   REC_SEGMENT_SECONDS    tamanho do bloco em segundos (padrao: 600 = 10 min)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

STREAM="${1:-main}"
REC_DIR="${REC_DIR:-$HERE/../../recordings}"
SEG="${REC_SEGMENT_SECONDS:-600}"
NOVOS="$REC_DIR/novos"

cam_need ffmpeg || exit 1
mkdir -p "$NOVOS"

IP=$(cam_find_ip) || { echo "Camera nao encontrada na rede. Ela esta ligada?" >&2; exit 1; }
URL=$(cam_rtsp_url "$IP" "$STREAM")

echo "Gravando $URL"
echo "Blocos de $((SEG/60)) min em: $NOVOS"
echo "Ctrl+C para parar."

# UDP (unico transporte aceito) + genpts porque a camera nao manda timestamp.
# Video copiado sem recodificar; audio em AAC para o container mp4.
exec ffmpeg -hide_banner -loglevel warning \
  -rtsp_transport udp -fflags +genpts \
  -i "$URL" \
  -map 0 -c:v copy -c:a aac \
  -f segment -segment_time "$SEG" -segment_format mp4 -reset_timestamps 1 -strftime 1 \
  "$NOVOS/%Y-%m-%d_%H-%M-%S.mp4"
