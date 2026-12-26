#!/usr/bin/env bash
# Metodo 2: gestao das gravacoes. Organiza os blocos em tres pastas:
#   novos/    gravacoes recentes (a retencao apaga os mais antigos daqui)
#   salvos/   protegidas; a retencao nunca apaga
#   lixeira/  apagadas, mas recuperaveis ate esvaziar
#
# Uso:
#   ./camera-manage.sh list
#   ./camera-manage.sh save    <arquivo>   # protege (novos -> salvos)
#   ./camera-manage.sh unsave  <arquivo>   # desprotege (salvos -> novos)
#   ./camera-manage.sh trash   <arquivo>   # apaga de forma recuperavel (-> lixeira)
#   ./camera-manage.sh restore <arquivo>   # recupera da lixeira (-> novos)
#   ./camera-manage.sh empty-trash         # esvazia a lixeira de vez
#
# <arquivo> pode ser so o nome (ex: 2026-12-26_14-00-00.mp4).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

REC_DIR="${REC_DIR:-$HERE/../../recordings}"
NOVOS="$REC_DIR/novos"
SALVOS="$REC_DIR/salvos"
LIXEIRA="$REC_DIR/lixeira"
mkdir -p "$NOVOS" "$SALVOS" "$LIXEIRA"

# move_one <pasta_origem> <pasta_destino> <nome>
move_one() {
  local src="$1" dst="$2" name="$3"
  name="$(basename -- "$name")"
  if [ ! -e "$src/$name" ]; then
    echo "Nao encontrei '$name' em $(basename "$src")/." >&2
    return 1
  fi
  mkdir -p "$dst"
  mv -n -- "$src/$name" "$dst/$name"
  echo "ok: $name -> $(basename "$dst")/"
}

listar() {
  local pasta="$1" rotulo="$2" n
  n=$(find "$pasta" -maxdepth 1 -type f 2>/dev/null | wc -l)
  echo "== $rotulo ($n) =="
  ls -1tr "$pasta" 2>/dev/null | sed 's/^/  /' || true
  echo
}

cmd="${1:-list}"
arg="${2:-}"

case "$cmd" in
  list)
    listar "$NOVOS" "novos"
    listar "$SALVOS" "salvos"
    listar "$LIXEIRA" "lixeira"
    ;;
  save)    [ -n "$arg" ] || { echo "Uso: save <arquivo>" >&2; exit 1; }; move_one "$NOVOS"   "$SALVOS"  "$arg" ;;
  unsave)  [ -n "$arg" ] || { echo "Uso: unsave <arquivo>" >&2; exit 1; }; move_one "$SALVOS"  "$NOVOS"   "$arg" ;;
  trash)   [ -n "$arg" ] || { echo "Uso: trash <arquivo>" >&2; exit 1; }; move_one "$NOVOS"   "$LIXEIRA" "$arg" ;;
  restore) [ -n "$arg" ] || { echo "Uso: restore <arquivo>" >&2; exit 1; }; move_one "$LIXEIRA" "$NOVOS"   "$arg" ;;
  empty-trash)
    n=$(find "$LIXEIRA" -maxdepth 1 -type f 2>/dev/null | wc -l)
    rm -f -- "$LIXEIRA"/* 2>/dev/null || true
    echo "lixeira esvaziada ($n arquivo(s) apagado(s) de vez)."
    ;;
  *)
    echo "Comando desconhecido: $cmd" >&2
    echo "Use: list | save | unsave | trash | restore | empty-trash" >&2
    exit 1
    ;;
esac
