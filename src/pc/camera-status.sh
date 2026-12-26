#!/usr/bin/env bash
# Status rapido: diz se a camera esta online, em que IP, quais portas estao abertas,
# e quanto as gravacoes estao ocupando.
#
# Uso:
#   ./camera-status.sh
# Variaveis:
#   REC_DIR   pasta base das gravacoes (padrao: ../../recordings)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$HERE/lib/common.sh"

REC_DIR="${REC_DIR:-$HERE/../../recordings}"

echo "== Camera =="
IP=$(cam_find_ip) || true
if [ -n "${IP:-}" ]; then
  echo "estado: online"
  echo "IP:     $IP   (MAC $CAM_MAC)"
  for p in 554 5000; do
    if (echo > "/dev/tcp/$IP/$p") 2>/dev/null; then
      echo "porta $p: aberta"
    else
      echo "porta $p: fechada"
    fi
  done
else
  echo "estado: OFFLINE (nao encontrada na rede)"
fi

echo
echo "== Gravacoes ($REC_DIR) =="
if [ -d "$REC_DIR" ]; then
  for sub in novos salvos lixeira; do
    d="$REC_DIR/$sub"
    if [ -d "$d" ]; then
      n=$(find "$d" -maxdepth 1 -type f 2>/dev/null | wc -l)
      sz=$(du -sh "$d" 2>/dev/null | awk '{print $1}')
      echo "$sub: $n arquivo(s), ${sz:-0}"
    else
      echo "$sub: (sem pasta)"
    fi
  done
  echo "disco:  $(df -h "$REC_DIR" 2>/dev/null | awk 'NR==2{print $4" livres de "$2}')"
else
  echo "(ainda nao ha pasta de gravacoes)"
fi
