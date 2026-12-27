#!/usr/bin/env bash
# Metodo 2 (opcional): detecta movimento no stream da camera e registra eventos.
#
# Le o stream por RTSP (UDP), mede a mudanca de cena quadro a quadro e, quando
# o movimento se sustenta por alguns quadros, grava uma linha no log e salva um
# snapshot do momento. Nao recodifica nem grava video continuo; para isso use o
# camera-record.sh em paralelo.
#
# Como separa movimento de ruido:
#   - Analisa em baixa taxa (fps), reduzido, em tons de cinza e com leve blur,
#     o que derruba o ruido de compressao e o "pulo" visual dos keyframes.
#   - So confirma o evento quando a pontuacao passa do limiar por N quadros
#     seguidos. Picos isolados de keyframe (um quadro so) sao ignorados.
#   - Depois de um evento, espera o cooldown antes de registrar o proximo.
#
# Uso:
#   ./camera-motion.sh [main|sub]
# Variaveis:
#   MOTION_DIR        pasta dos eventos (padrao: ../../recordings/eventos)
#   MOTION_THRESHOLD  limiar da pontuacao de movimento (padrao: 0.30)
#   MOTION_FPS        quadros por segundo analisados (padrao: 4)
#   MOTION_MIN_HITS   quadros seguidos acima do limiar para confirmar (padrao: 2)
#   MOTION_COOLDOWN   segundos de espera entre eventos (padrao: 10)
#   MOTION_SNAPSHOT   1 salva um jpg por evento, 0 so registra no log (padrao: 1)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

STREAM="${1:-sub}"
MOTION_DIR="${MOTION_DIR:-$HERE/../../recordings/eventos}"
THRESHOLD="${MOTION_THRESHOLD:-0.30}"
FPS="${MOTION_FPS:-4}"
MIN_HITS="${MOTION_MIN_HITS:-2}"
COOLDOWN="${MOTION_COOLDOWN:-10}"
SNAPSHOT="${MOTION_SNAPSHOT:-1}"
LOG="$MOTION_DIR/motion.log"

cam_need ffmpeg || exit 1
mkdir -p "$MOTION_DIR"

# Encerra limpo no Ctrl+C ou no stop do systemd.
trap 'exit 0' INT TERM

IP=$(cam_find_ip) || { echo "Camera nao encontrada na rede. Ela esta ligada?" >&2; exit 1; }
URL=$(cam_rtsp_url "$IP" "$STREAM")

echo "Detectando movimento em $URL"
echo "Limiar $THRESHOLD, confirma com $MIN_HITS quadros seguidos, cooldown ${COOLDOWN}s."
echo "Eventos em: $LOG"
echo "Ctrl+C para parar."

# Captura um quadro do momento do evento, numa conexao curta. Em background
# para nao travar a leitura das pontuacoes. UDP e o unico transporte aceito.
grab_snapshot() {
  local ts="$1" out="$MOTION_DIR/$1.jpg"
  ffmpeg -hide_banner -loglevel error -rtsp_transport udp -i "$URL" \
    -frames:v 1 -q:v 3 "$out" >/dev/null 2>&1 &
}

hits=0
last_event=0

# scdet imprime a pontuacao de cada quadro. O pre-processamento (reduzir, cinza,
# blur) acontece antes dele. Lemos a pontuacao linha a linha.
stdbuf -oL -eL ffmpeg -hide_banner -loglevel info -rtsp_transport udp -i "$URL" \
  -an -vf "fps=$FPS,scale=320:180,format=gray,boxblur=2:1,scdet=threshold=0" \
  -f null - 2>&1 \
  | stdbuf -oL grep -oP 'scd\.score:\s*\K[0-9.]+' \
  | while read -r score; do
      if awk -v s="$score" -v t="$THRESHOLD" 'BEGIN{exit !(s+0 > t+0)}'; then
        hits=$((hits + 1))
      else
        hits=0
      fi
      if [ "$hits" -ge "$MIN_HITS" ]; then
        now=$(date +%s)
        if [ $((now - last_event)) -ge "$COOLDOWN" ]; then
          last_event=$now
          ts=$(date '+%Y-%m-%d_%H-%M-%S')
          echo "$(date '+%Y-%m-%d %H:%M:%S') movimento (score $score)" | tee -a "$LOG"
          [ "$SNAPSHOT" = "1" ] && grab_snapshot "$ts"
        fi
      fi
    done
