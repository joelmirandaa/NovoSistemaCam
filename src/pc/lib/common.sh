#!/usr/bin/env bash
# Funções comuns do NovoSistemaCam (scripts do lado do PC).
# Use com: source "$(dirname "$0")/lib/common.sh"

# Configuração (pode sobrescrever por variável de ambiente)
CAM_MAC="${CAM_MAC:-c0:4b:24:f4:28:b5}"
CAM_SUBNET="${CAM_SUBNET:-192.168.1}"

# Descobre o IP da câmera pelo MAC. O IP muda por DHCP, então nunca fixamos.
# Imprime o IP e retorna 0 se achar; retorna 1 se não achar.
cam_find_ip() {
  local ip
  ip=$(_cam_ip_from_neigh) && { echo "$ip"; return 0; }

  # popula a tabela ARP varrendo a sub-rede
  local i
  for i in $(seq 1 254); do ping -c1 -W1 "$CAM_SUBNET.$i" >/dev/null 2>&1 & done
  wait

  # a resolucao do vizinho e assincrona, ainda mais no Wi-Fi: espera o lladdr
  # aparecer em vez de ler a tabela uma vez so logo apos o sweep.
  for i in $(seq 1 10); do
    ip=$(_cam_ip_from_neigh) && { echo "$ip"; return 0; }
    sleep 0.5
  done
  return 1
}

# Le o IP da camera na tabela de vizinhos. So aceita entrada com lladdr
# resolvido (ignora FAILED/INCOMPLETE). Retorna 1 se nao houver.
_cam_ip_from_neigh() {
  local ip
  ip=$(ip neigh | awk -v m="$CAM_MAC" \
    'tolower($0) ~ tolower(m) && /lladdr/ {print $1; exit}')
  [ -n "$ip" ] && { echo "$ip"; return 0; }
  return 1
}

# Monta a URL RTSP. $1 = IP, $2 = main|sub (padrão sub).
cam_rtsp_url() {
  local ip="$1" stream="${2:-sub}" path
  case "$stream" in
    main) path="onvif1" ;;
    *)    path="onvif2" ;;
  esac
  echo "rtsp://$ip:554/$path"
}

# Garante que um comando existe.
cam_need() {
  command -v "$1" >/dev/null || { echo "Falta '$1'. Instale antes de continuar." >&2; return 1; }
}
