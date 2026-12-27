#!/usr/bin/env bash
# Painel clicavel do NovoSistemaCam (lado do PC). Junta todas as funcoes num so
# lugar, com botoes, sem precisar de terminal. Pensado para abrir por um atalho
# (dois cliques) no menu de aplicativos.
#
# Funcoes: ver ao vivo, webcam virtual, gravar, deteccao de movimento com clipe,
# abrir e gerenciar gravacoes, status e servicos do systemd.
#
# Requisitos: zenity (ja vem no GNOME), e os scripts deste diretorio.
#
# As funcoes continuas (webcam, gravar, movimento) rodam em segundo plano
# enquanto o painel estiver aberto, controladas aqui pelos botoes de ligar e
# desligar. Para deixar rodando sozinho no boot, use a secao Servicos.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REC_DIR="${REC_DIR:-$HERE/../../recordings}"
RUNDIR="${XDG_RUNTIME_DIR:-/tmp}/novosistemacam"
mkdir -p "$RUNDIR"

need_zenity() {
  command -v zenity >/dev/null || {
    echo "O painel precisa do zenity. Instale com: sudo apt install -y zenity" >&2
    exit 1
  }
}
need_zenity

info()  { zenity --info --title "NovoSistemaCam" --width 360 --text "$1"; }
erro()  { zenity --error --title "NovoSistemaCam" --width 420 --text "$1"; }

# --- controle de processos em segundo plano (por pidfile) ---------------------

is_running() {
  local pf="$RUNDIR/$1.pid" pid
  [ -f "$pf" ] || return 1
  pid=$(cat "$pf" 2>/dev/null) || return 1
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    return 0
  fi
  rm -f "$pf"
  return 1
}

# start_bg <nome> <script> [args...]
start_bg() {
  local name="$1"; shift
  local log="$RUNDIR/$name.log"
  setsid "$@" >"$log" 2>&1 &
  echo $! > "$RUNDIR/$name.pid"
}

stop_bg() {
  local pf="$RUNDIR/$1.pid" pid
  [ -f "$pf" ] || return 0
  pid=$(cat "$pf" 2>/dev/null) || true
  if [ -n "${pid:-}" ]; then
    kill -TERM -"$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
  fi
  rm -f "$pf"
}

estado() { is_running "$1" && echo "ligado" || echo "desligado"; }

# Liga, confere se subiu e, se caiu na hora, mostra o motivo do log.
toggle_bg() {
  local name="$1" rotulo="$2"; shift 2
  if is_running "$name"; then
    stop_bg "$name"
    info "$rotulo: desligado."
    return
  fi
  start_bg "$name" "$@"
  sleep 2
  if is_running "$name"; then
    info "$rotulo: ligado."
  else
    erro "$rotulo nao iniciou.\n\nMotivo:\n$(tail -n 6 "$RUNDIR/$name.log" 2>/dev/null)"
  fi
}

# --- acoes --------------------------------------------------------------------

ver_ao_vivo() {
  setsid "$HERE/camera-view.sh" sub >"$RUNDIR/view.log" 2>&1 &
  info "Abrindo a visualizacao ao vivo (janela do player)."
}

webcam() {
  toggle_bg webcam "Webcam virtual" "$HERE/camera-webcam.sh" main
}

gravar() {
  toggle_bg record "Gravacao" "$HERE/camera-record.sh" main
}

movimento() {
  MOTION_CLIP=1 toggle_bg motion "Deteccao de movimento" "$HERE/camera-motion.sh" sub
}

abrir_gravacoes() {
  mkdir -p "$REC_DIR"
  command -v xdg-open >/dev/null && setsid xdg-open "$REC_DIR" >/dev/null 2>&1 &
  info "Abrindo a pasta de gravacoes:\n$REC_DIR"
}

mostrar_status() {
  local out
  out=$("$HERE/camera-status.sh" 2>&1 || true)
  echo "$out" | zenity --text-info --title "Status" --width 620 --height 440
}

gerenciar() {
  local sel folder action
  while true; do
    local rows=()
    local f pasta
    for pasta in novos salvos lixeira; do
      while IFS= read -r f; do
        [ -n "$f" ] && rows+=("$pasta" "$f")
      done < <(ls -1tr "$REC_DIR/$pasta" 2>/dev/null || true)
    done
    if [ "${#rows[@]}" -eq 0 ]; then
      info "Ainda nao ha gravacoes em:\n$REC_DIR"
      return
    fi
    sel=$(zenity --list --title "Gerenciar gravacoes" --width 680 --height 460 \
      --text "Escolha um arquivo e clique OK para agir. 'Esvaziar lixeira' remove de vez." \
      --column "Pasta" --column "Arquivo" "${rows[@]}" \
      --print-column=2 --extra-button "Esvaziar lixeira") && rc=0 || rc=$?
    # botao extra volta no stdout com codigo != 0
    if [ "${rc:-0}" -ne 0 ]; then
      if [ "$sel" = "Esvaziar lixeira" ]; then
        if zenity --question --width 380 \
             --text "Esvaziar a lixeira de vez? Isso nao tem volta."; then
          "$HERE/camera-manage.sh" empty-trash >/dev/null 2>&1 && info "Lixeira esvaziada."
        fi
        continue
      fi
      return
    fi
    [ -z "$sel" ] && return
    # descobre em qual pasta o arquivo esta
    folder=""
    for pasta in novos salvos lixeira; do
      [ -e "$REC_DIR/$pasta/$sel" ] && { folder="$pasta"; break; }
    done
    action=$(zenity --list --title "$sel" --width 360 --height 300 \
      --text "O que fazer com este arquivo? (esta em: $folder)" \
      --column "Acao" "Salvar (proteger)" "Mover para lixeira" "Restaurar da lixeira" \
      "Ver o video") && rc2=0 || rc2=$?
    [ "${rc2:-0}" -ne 0 ] && continue
    case "$action" in
      "Salvar (proteger)")   "$HERE/camera-manage.sh" save "$sel"    >/dev/null 2>&1 && info "Protegido: $sel" ;;
      "Mover para lixeira")   "$HERE/camera-manage.sh" trash "$sel"   >/dev/null 2>&1 && info "Na lixeira: $sel" ;;
      "Restaurar da lixeira") "$HERE/camera-manage.sh" restore "$sel" >/dev/null 2>&1 && info "Restaurado: $sel" ;;
      "Ver o video")          [ -n "$folder" ] && setsid mpv "$REC_DIR/$folder/$sel" >/dev/null 2>&1 & ;;
    esac
  done
}

servicos() {
  local st action
  st=$(systemctl --user is-active novosistemacam-record.service 2>/dev/null || echo "-")
  local sm
  sm=$(systemctl --user is-active novosistemacam-motion.service 2>/dev/null || echo "-")
  action=$(zenity --list --title "Servicos (systemd)" --width 460 --height 360 \
    --text "Servicos sobem sozinhos no boot. Estado agora:\n  gravador: $st    movimento: $sm" \
    --column "Acao" \
    "Instalar servicos" \
    "Ligar gravador + retencao (boot)" \
    "Ligar deteccao de movimento (boot)" \
    "Desligar todos" \
    "Ver estado detalhado") && rc=0 || rc=$?
  [ "${rc:-0}" -ne 0 ] && return
  case "$action" in
    "Instalar servicos")
      "$HERE/install-service.sh" main >"$RUNDIR/install.log" 2>&1 \
        && info "Servicos instalados. Agora ligue o que quiser nesta mesma tela." \
        || erro "Falha ao instalar.\n$(tail -n 6 "$RUNDIR/install.log")" ;;
    "Ligar gravador + retencao (boot)")
      systemctl --user enable --now novosistemacam-record.service novosistemacam-retention.timer \
        >/dev/null 2>&1 && info "Gravador e retencao ligados no boot." \
        || erro "Nao consegui ligar. Instale os servicos primeiro." ;;
    "Ligar deteccao de movimento (boot)")
      systemctl --user enable --now novosistemacam-motion.service \
        >/dev/null 2>&1 && info "Deteccao de movimento ligada no boot." \
        || erro "Nao consegui ligar. Instale os servicos primeiro." ;;
    "Desligar todos")
      systemctl --user disable --now novosistemacam-record.service \
        novosistemacam-retention.timer novosistemacam-motion.service >/dev/null 2>&1 || true
      info "Servicos desligados." ;;
    "Ver estado detalhado")
      { systemctl --user status novosistemacam-record.service novosistemacam-motion.service \
          novosistemacam-retention.timer --no-pager 2>&1 || true; } \
        | zenity --text-info --title "Estado dos servicos" --width 700 --height 480 ;;
  esac
}

# --- menu principal -----------------------------------------------------------

while true; do
  escolha=$(zenity --list --title "NovoSistemaCam" --width 520 --height 460 \
    --text "Camera da garagem. Escolha uma funcao." \
    --column "Funcao" --column "Estado" \
    "Ver ao vivo"              "" \
    "Webcam virtual"           "$(estado webcam)" \
    "Gravar"                   "$(estado record)" \
    "Deteccao de movimento"    "$(estado motion)" \
    "Abrir gravacoes"          "" \
    "Gerenciar gravacoes"      "" \
    "Status"                   "" \
    "Servicos (systemd)"       "" \
    "Sair"                     "" \
    --print-column=1) && rc=0 || rc=$?
  [ "${rc:-0}" -ne 0 ] && break
  case "$escolha" in
    "Ver ao vivo")            ver_ao_vivo ;;
    "Webcam virtual")         webcam ;;
    "Gravar")                 gravar ;;
    "Deteccao de movimento")  movimento ;;
    "Abrir gravacoes")        abrir_gravacoes ;;
    "Gerenciar gravacoes")    gerenciar ;;
    "Status")                 mostrar_status ;;
    "Servicos (systemd)")     servicos ;;
    "Sair"|"")                break ;;
  esac
done
