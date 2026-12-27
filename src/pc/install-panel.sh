#!/usr/bin/env bash
# Instala o atalho do painel no menu de aplicativos, sem sudo. Depois disso, o
# NovoSistemaCam aparece na lista de apps e abre com dois cliques.
#
# Uso:
#   ./install-panel.sh            # instala o atalho do painel (e o de ver ao vivo)
#   ./install-panel.sh --remove   # remove os atalhos
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
PANEL="$DEST/novosistemacam.desktop"
LIVE="$DEST/novosistemacam-aovivo.desktop"

if [ "${1:-}" = "--remove" ]; then
  rm -f "$PANEL" "$LIVE"
  command -v update-desktop-database >/dev/null && update-desktop-database "$DEST" 2>/dev/null || true
  echo "Atalhos removidos."
  exit 0
fi

command -v zenity >/dev/null || echo "Aviso: zenity nao encontrado. Instale com: sudo apt install -y zenity"

# garante que os scripts sao executaveis
chmod +x "$HERE"/*.sh

mkdir -p "$DEST"
sed -e "s#__PCDIR__#$HERE#g" "$HERE/NovoSistemaCam.desktop" > "$PANEL"
sed -e "s#__PCDIR__#$HERE#g" "$HERE/Camera-Garagem.desktop" > "$LIVE"
chmod +x "$PANEL" "$LIVE"

command -v update-desktop-database >/dev/null && update-desktop-database "$DEST" 2>/dev/null || true

echo "Atalho instalado: $PANEL"
echo "Procure por 'NovoSistemaCam' no menu de aplicativos e abra com dois cliques."
echo "Para remover: ./install-panel.sh --remove"
