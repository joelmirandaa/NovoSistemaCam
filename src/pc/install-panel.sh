#!/usr/bin/env bash
# Instala o atalho do painel no menu de aplicativos, sem sudo. Depois disso, o
# NovoSistemaCam aparece na lista de apps e abre com dois cliques.
#
# Uso:
#   ./install-panel.sh            # instala o atalho do painel no menu
#   ./install-panel.sh --remove   # remove o atalho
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

# o painel principal e o app GTK (camera-gui.py); o zenity (camera-panel.sh)
# fica como alternativa para quem nao tem o GTK do Python.
if ! python3 -c 'import gi; gi.require_version("Gtk","3.0")' 2>/dev/null; then
  echo "Aviso: GTK do Python nao encontrado. Instale com: sudo apt install -y python3-gi gir1.2-gtk-3.0"
  echo "Sem ele, o atalho cai no painel simples (zenity)."
fi
command -v zenity >/dev/null || echo "Aviso: zenity (alternativa) nao encontrado: sudo apt install -y zenity"

# garante que os scripts sao executaveis
chmod +x "$HERE"/*.sh "$HERE"/*.py 2>/dev/null || true

# o painel ja tem o botao de ver ao vivo, entao instala so um atalho.
# o --remove ainda apaga o atalho antigo de ver ao vivo, se existir.
mkdir -p "$DEST"
rm -f "$LIVE"
sed -e "s#__PCDIR__#$HERE#g" "$HERE/NovoSistemaCam.desktop" > "$PANEL"
chmod +x "$PANEL"

command -v update-desktop-database >/dev/null && update-desktop-database "$DEST" 2>/dev/null || true

echo "Atalho instalado: $PANEL"
echo "Procure por 'NovoSistemaCam' no menu de aplicativos e abra com dois cliques."
echo "Para remover: ./install-panel.sh --remove"
