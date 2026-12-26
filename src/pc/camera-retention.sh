#!/usr/bin/env bash
# Metodo 2: retencao. Mantem a pasta de gravacoes novas abaixo de um limite de
# tamanho, apagando os blocos mais antigos primeiro. Nunca toca em recordings/salvos.
#
# Rode de vez em quando (manual, cron, ou em laco). Exemplo de cron a cada 10 min:
#   */10 * * * * REC_MAX_GB=50 /caminho/para/camera-retention.sh
#
# Uso:
#   ./camera-retention.sh
# Variaveis:
#   REC_DIR      pasta base das gravacoes (padrao: ../../recordings)
#   REC_MAX_GB   tamanho maximo da pasta novos, em GB (padrao: 50)
#   REC_MAX_KB   limite em KB; se definido, tem prioridade sobre REC_MAX_GB
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

REC_DIR="${REC_DIR:-$HERE/../../recordings}"
NOVOS="$REC_DIR/novos"
MAX_GB="${REC_MAX_GB:-50}"
MAX_KB="${REC_MAX_KB:-$(( MAX_GB * 1024 * 1024 ))}"

[ -d "$NOVOS" ] || { echo "Nada para limpar: $NOVOS nao existe."; exit 0; }

dir_kb() { du -sk "$NOVOS" 2>/dev/null | awk '{print $1}'; }

usado=$(dir_kb)
echo "Pasta novos: $(( usado / 1024 )) MB (limite: $(( MAX_KB / 1024 )) MB)."

apagados=0
while [ "$(dir_kb)" -gt "$MAX_KB" ]; do
  # o arquivo mais antigo por data de modificacao
  antigo=$(ls -1tr "$NOVOS" 2>/dev/null | head -1)
  [ -z "$antigo" ] && break
  rm -f -- "$NOVOS/$antigo"
  echo "apagado (antigo): $antigo"
  apagados=$(( apagados + 1 ))
done

if [ "$apagados" -eq 0 ]; then
  echo "Abaixo do limite, nada a apagar."
else
  echo "Retencao concluida. $apagados bloco(s) apagado(s). Agora: $(( $(dir_kb) / 1024 )) MB."
fi
