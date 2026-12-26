#!/usr/bin/env bash
# Instala o gravador e a retencao como servicos de usuario do systemd (sem sudo).
# Depois disso, a gravacao sobe sozinha no login e a retencao roda a cada 10 min.
#
# Uso:
#   ./install-service.sh [main|sub] [--enable]
#     main|sub   qual stream gravar (padrao: main)
#     --enable   ja ativa e inicia os servicos agora
#
# Para gravar mesmo com voce deslogado (24h), rode uma vez:
#   sudo loginctl enable-linger "$USER"
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

STREAM="main"
ENABLE=0
for a in "$@"; do
  case "$a" in
    main|sub) STREAM="$a" ;;
    --enable) ENABLE=1 ;;
    *) echo "Argumento desconhecido: $a" >&2; exit 1 ;;
  esac
done

DEST="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
mkdir -p "$DEST"

gen() {
  sed -e "s#__PCDIR__#$HERE#g" -e "s#__STREAM__#$STREAM#g" \
    "$HERE/systemd/$1" > "$DEST/$1"
  echo "instalado: $DEST/$1"
}

gen novosistemacam-record.service
gen novosistemacam-retention.service
gen novosistemacam-retention.timer

systemctl --user daemon-reload
echo "Units recarregadas (stream: $STREAM)."

if [ "$ENABLE" -eq 1 ]; then
  systemctl --user enable --now novosistemacam-record.service
  systemctl --user enable --now novosistemacam-retention.timer
  echo "Servicos ativados e iniciados."
else
  echo
  echo "Para ativar e iniciar agora:"
  echo "  systemctl --user enable --now novosistemacam-record.service"
  echo "  systemctl --user enable --now novosistemacam-retention.timer"
fi
echo
echo "Para gravar mesmo deslogado (24h): sudo loginctl enable-linger \"$USER\""
echo "Ver estado:   systemctl --user status novosistemacam-record.service"
echo "Ver log:      journalctl --user -u novosistemacam-record.service -f"
