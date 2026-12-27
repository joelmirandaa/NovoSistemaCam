#!/usr/bin/env bash
# Instala o gravador e a retencao como servicos de usuario do systemd (sem sudo).
# Depois disso, a gravacao sobe sozinha no login e a retencao roda a cada 10 min.
#
# Uso:
#   ./install-service.sh [main|sub] [--enable] [--motion]
#     main|sub   qual stream gravar (padrao: main)
#     --enable   ja ativa e inicia o gravador e a retencao agora
#     --motion   tambem ativa e inicia a deteccao de movimento agora
#
# Para gravar mesmo com voce deslogado (24h), rode uma vez:
#   sudo loginctl enable-linger "$USER"
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

STREAM="main"
ENABLE=0
MOTION=0
for a in "$@"; do
  case "$a" in
    main|sub) STREAM="$a" ;;
    --enable) ENABLE=1 ;;
    --motion) MOTION=1 ;;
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
gen novosistemacam-motion.service

systemctl --user daemon-reload
echo "Units recarregadas (stream: $STREAM)."

if [ "$ENABLE" -eq 1 ]; then
  systemctl --user enable --now novosistemacam-record.service
  systemctl --user enable --now novosistemacam-retention.timer
  echo "Gravador e retencao ativados e iniciados."
else
  echo
  echo "Para ativar e iniciar o gravador e a retencao:"
  echo "  systemctl --user enable --now novosistemacam-record.service"
  echo "  systemctl --user enable --now novosistemacam-retention.timer"
fi

if [ "$MOTION" -eq 1 ]; then
  systemctl --user enable --now novosistemacam-motion.service
  echo "Deteccao de movimento ativada e iniciada."
else
  echo
  echo "Para ativar e iniciar a deteccao de movimento:"
  echo "  systemctl --user enable --now novosistemacam-motion.service"
fi
echo
echo "Para rodar mesmo deslogado (24h): sudo loginctl enable-linger \"$USER\""
echo "Ver estado:   systemctl --user status novosistemacam-record.service"
echo "Ver log:      journalctl --user -u novosistemacam-record.service -f"
echo "Movimento:    systemctl --user status novosistemacam-motion.service"
