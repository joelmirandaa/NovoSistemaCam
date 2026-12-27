#!/usr/bin/env bash
# Metodo 2 (opcional): detecta movimento no stream da camera e registra eventos.
#
# Le o stream por RTSP (UDP), mede a mudanca de cena quadro a quadro e, quando
# o movimento se sustenta por alguns quadros, registra um evento. Para cada
# evento salva um snapshot e, no modo clipe, tambem um trecho de video com
# alguns segundos antes e depois do movimento.
#
# Como separa movimento de ruido:
#   - Analisa em baixa taxa (fps), reduzido, em tons de cinza e com leve blur,
#     o que derruba o ruido de compressao e o "pulo" visual dos keyframes.
#   - So confirma o evento quando a pontuacao passa do limiar por N quadros
#     seguidos. Picos isolados de keyframe (um quadro so) sao ignorados.
#   - Depois de um evento, espera o cooldown antes de registrar o proximo.
#
# Clipe com pre-roll: no modo clipe, a mesma conexao que detecta tambem grava o
# stream em segmentos curtos num buffer circular. No evento, os segmentos que
# cobrem a janela (antes + depois) sao juntados num mp4, sem recodificar. Assim
# o clipe inclui o instante anterior ao movimento, que seria perdido se a
# gravacao so comecasse depois de detectar.
#
# Uso:
#   ./camera-motion.sh [main|sub]
# Variaveis:
#   MOTION_DIR        pasta dos eventos (padrao: ../../recordings/eventos)
#   MOTION_THRESHOLD  limiar da pontuacao de movimento (padrao: 0.30)
#   MOTION_FPS        quadros por segundo analisados (padrao: 4)
#   MOTION_MIN_HITS   quadros seguidos acima do limiar para confirmar (padrao: 2)
#   MOTION_COOLDOWN   segundos de espera entre eventos (padrao: 10)
#   MOTION_SNAPSHOT   1 salva um jpg por evento, 0 nao salva (padrao: 1)
#   MOTION_CLIP       1 grava um clipe de video por evento, 0 nao (padrao: 0)
#   MOTION_PREROLL    segundos de video antes do movimento, no clipe (padrao: 6)
#   MOTION_POSTROLL   segundos de video depois do movimento, no clipe (padrao: 6)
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
CLIP="${MOTION_CLIP:-0}"
PREROLL="${MOTION_PREROLL:-6}"
POSTROLL="${MOTION_POSTROLL:-6}"
LOG="$MOTION_DIR/motion.log"
BUFFER="$MOTION_DIR/.buffer"
SEGT=2  # tamanho do segmento do buffer, em segundos (corta no keyframe)

cam_need ffmpeg || exit 1
mkdir -p "$MOTION_DIR"

# Encerra limpo no Ctrl+C ou no stop do systemd.
trap 'exit 0' INT TERM

IP=$(cam_find_ip) || { echo "Camera nao encontrada na rede. Ela esta ligada?" >&2; exit 1; }
URL=$(cam_rtsp_url "$IP" "$STREAM")

echo "Detectando movimento em $URL"
echo "Limiar $THRESHOLD, confirma com $MIN_HITS quadros seguidos, cooldown ${COOLDOWN}s."
[ "$CLIP" = "1" ] && echo "Clipe por evento: ${PREROLL}s antes + ${POSTROLL}s depois."
echo "Eventos em: $LOG"
echo "Ctrl+C para parar."

# Captura um quadro do momento do evento, numa conexao curta. Em background
# para nao travar a leitura das pontuacoes. Usado so fora do modo clipe.
grab_snapshot() {
  local ts="$1"
  ffmpeg -hide_banner -loglevel error -rtsp_transport udp -i "$URL" \
    -frames:v 1 -q:v 3 "$MOTION_DIR/$ts.jpg" >/dev/null 2>&1 &
}

# Monta o clipe do evento a partir do buffer. $1 = carimbo de tempo do arquivo,
# $2 = epoch do evento. Roda em background: espera o pos-roll para os segmentos
# seguintes serem gravados, junta os que cobrem a janela e, se pedido, tira o
# snapshot do proprio clipe (sem abrir uma segunda conexao).
assemble_clip() {
  local ts="$1" epoch="$2"
  sleep "$POSTROLL"
  local since=$((epoch - PREROLL))
  local list clip
  list=$(mktemp)
  clip="$MOTION_DIR/$ts.mp4"
  # segmentos cujo fim (mtime) caiu depois do inicio da janela, em ordem de tempo
  find "$BUFFER" -name 'seg-*.ts' -newermt "@$since" -printf '%T@\t%p\n' \
    | sort -n | cut -f2- | sed "s/^/file '/; s/$/'/" > "$list"
  if [ ! -s "$list" ]; then
    rm -f "$list"
    return
  fi
  ffmpeg -hide_banner -loglevel error -f concat -safe 0 -i "$list" -c copy "$clip" >/dev/null 2>&1 || true
  rm -f "$list"
  if [ "$SNAPSHOT" = "1" ] && [ -f "$clip" ]; then
    ffmpeg -hide_banner -loglevel error -ss "$PREROLL" -i "$clip" \
      -frames:v 1 -q:v 3 "$MOTION_DIR/$ts.jpg" >/dev/null 2>&1 || true
  fi
}

# Monta o comando do ffmpeg. No modo clipe, alem da saida de deteccao (null),
# grava o stream em segmentos num buffer circular, pela mesma conexao.
FFM=(ffmpeg -hide_banner -loglevel info -rtsp_transport udp -fflags +genpts -i "$URL")
if [ "$CLIP" = "1" ]; then
  mkdir -p "$BUFFER"
  # buffer com folga para cobrir pre-roll + pos-roll
  WRAP=$(( (PREROLL + POSTROLL) / SEGT + 12 ))
  FFM+=(-map 0:v -c:v copy -f segment -segment_time "$SEGT" -segment_wrap "$WRAP" \
        -reset_timestamps 1 "$BUFFER/seg-%03d.ts")
fi
FFM+=(-map 0:v -an -vf "fps=$FPS,scale=320:180,format=gray,boxblur=2:1,scdet=threshold=0" -f null -)

on_event() {
  local score="$1" ts epoch
  epoch=$(date +%s)
  ts=$(date '+%Y-%m-%d_%H-%M-%S')
  echo "$(date '+%Y-%m-%d %H:%M:%S') movimento (score $score)" | tee -a "$LOG"
  if [ "$CLIP" = "1" ]; then
    assemble_clip "$ts" "$epoch" &
  elif [ "$SNAPSHOT" = "1" ]; then
    grab_snapshot "$ts"
  fi
}

hits=0
last_event=0

# scdet imprime a pontuacao de cada quadro. Lemos a pontuacao linha a linha.
stdbuf -oL -eL "${FFM[@]}" 2>&1 \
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
          on_event "$score"
        fi
      fi
    done
