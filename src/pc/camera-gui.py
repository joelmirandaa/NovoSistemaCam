#!/usr/bin/env python3
# Painel do NovoSistemaCam: uma janela so, com o video ao vivo embutido em cima
# e todas as funcoes do lado do PC em botoes embaixo. Clica e roda.
#
# Reaproveita os scripts deste diretorio (webcam, gravar, movimento, gestao,
# status, servicos) e embute o player mpv dentro da janela pelo --wid.
#
# Requisitos: python3-gi (GTK 3), mpv, ffmpeg. Roda sob Xorg ou Xwayland.
import os
# Precisa ser X11 (Xwayland) para embutir o mpv pelo id da janela.
os.environ.setdefault("GDK_BACKEND", "x11")

import signal
import subprocess
import threading

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib

HERE = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.join(HERE, "lib", "common.sh")
REC_DIR = os.environ.get("REC_DIR", os.path.normpath(os.path.join(HERE, "..", "..", "recordings")))
RUNDIR = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "novosistemacam")
os.makedirs(RUNDIR, exist_ok=True)

CSS = b"""
window { background: #15161a; }
.titulo { font-size: 16px; font-weight: bold; color: #f2f3f5; }
.modo { font-size: 13px; color: #aeb3bb; }
.video { background: #000000; }
.aviso { font-size: 15px; color: #c9ced6; }
.barra { background: #1d1f26; padding: 8px; border-top: 1px solid #2a2d36; }
.acao { background: #2a2d36; color: #e6e8ec; border: none; border-radius: 8px;
        padding: 8px 12px; margin: 0 3px; }
.acao:hover { background: #343845; }
.on { background: #2f6fed; color: #ffffff; }
.on:hover { background: #3b79f0; }
.rec { background: #e0483d; color: #ffffff; }
.rec:hover { background: #ea5349; }
.lateral { background: #1a1c22; border-left: 1px solid #2a2d36; }
.dot_on { color: #46d369; font-size: 16px; }
.dot_off { color: #e0483d; font-size: 16px; }
textview, textview text { background: #15161a; color: #d7dbe2; }
"""


def shell(cmd):
    try:
        out = subprocess.check_output(["bash", "-lc", cmd], stderr=subprocess.DEVNULL, timeout=90)
        return out.decode().strip()
    except Exception:
        return ""


class Panel(Gtk.Window):
    def __init__(self):
        super().__init__(title="NovoSistemaCam")
        self.set_default_size(960, 640)
        self.set_icon_name("camera-video")

        self.ip = None
        self.procs = {"view": None, "webcam": None, "record": None, "motion": None}

        style = Gtk.CssProvider()
        style.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), style, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.add(root)

        # cabecalho
        head = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        head.set_margin_top(8); head.set_margin_bottom(8)
        head.set_margin_start(12); head.set_margin_end(12)
        titulo = Gtk.Label(label="NovoSistemaCam"); titulo.get_style_context().add_class("titulo")
        head.pack_start(titulo, False, False, 0)
        self.modo = Gtk.Label(label="iniciando..."); self.modo.get_style_context().add_class("modo")
        head.pack_start(self.modo, False, False, 8)
        self.dot = Gtk.Label(label="●"); self.dot.get_style_context().add_class("dot_off")
        head.pack_end(self.dot, False, False, 0)
        self.dot_txt = Gtk.Label(label="procurando camera"); self.dot_txt.get_style_context().add_class("modo")
        head.pack_end(self.dot_txt, False, False, 4)
        root.pack_start(head, False, False, 0)

        # area central: video + painel lateral
        meio = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        root.pack_start(meio, True, True, 0)

        self.overlay = Gtk.Overlay()
        self.video = Gtk.DrawingArea(); self.video.get_style_context().add_class("video")
        self.overlay.add(self.video)
        self.aviso = Gtk.Label(label="Procurando a camera na rede..."); self.aviso.get_style_context().add_class("aviso")
        self.overlay.add_overlay(self.aviso)
        meio.pack_start(self.overlay, True, True, 0)

        self.revealer = Gtk.Revealer()
        self.revealer.set_transition_type(Gtk.RevealerTransitionType.SLIDE_LEFT)
        lateral = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        lateral.get_style_context().add_class("lateral")
        lateral.set_size_request(360, -1)
        topo_lat = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        self.lat_titulo = Gtk.Label(label=""); self.lat_titulo.get_style_context().add_class("titulo")
        self.lat_titulo.set_margin_start(10); self.lat_titulo.set_margin_top(8)
        topo_lat.pack_start(self.lat_titulo, False, False, 0)
        fechar = Gtk.Button(label="x"); fechar.get_style_context().add_class("acao")
        fechar.set_margin_top(6); fechar.set_margin_end(6)
        fechar.connect("clicked", lambda *_: self.revealer.set_reveal_child(False))
        topo_lat.pack_end(fechar, False, False, 0)
        lateral.pack_start(topo_lat, False, False, 0)
        self.lat_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        sc = Gtk.ScrolledWindow(); sc.add(self.lat_box)
        lateral.pack_start(sc, True, True, 0)
        self.revealer.add(lateral)
        meio.pack_start(self.revealer, False, False, 0)

        # barra de botoes
        barra = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        barra.get_style_context().add_class("barra")
        barra.set_halign(Gtk.Align.CENTER)
        self.btn = {}
        def addbtn(key, rotulo, cb):
            b = Gtk.Button(label=rotulo); b.get_style_context().add_class("acao")
            b.connect("clicked", cb); barra.pack_start(b, False, False, 0); self.btn[key] = b
        addbtn("view", "Ver ao vivo", lambda *_: self.start_view())
        addbtn("webcam", "Webcam", lambda *_: self.toggle("webcam"))
        addbtn("record", "Gravar", lambda *_: self.toggle("record"))
        addbtn("motion", "Movimento", lambda *_: self.toggle("motion"))
        addbtn("open", "Abrir gravacoes", lambda *_: self.open_recordings())
        addbtn("manage", "Gerenciar", lambda *_: self.panel_manage())
        addbtn("status", "Status", lambda *_: self.panel_status())
        addbtn("svc", "Servicos", lambda *_: self.panel_services())
        root.pack_start(barra, False, False, 0)

        self.connect("destroy", self.on_quit)
        self.video.connect("realize", lambda *_: self.boot())

    # --- ciclo de vida -------------------------------------------------------
    def boot(self):
        threading.Thread(target=self._discover, daemon=True).start()
        GLib.timeout_add_seconds(5, self._poll_online)

    def _discover(self):
        ip = shell("source '%s' && cam_find_ip" % LIB)
        GLib.idle_add(self._on_ip, ip)

    def _on_ip(self, ip):
        if ip:
            self.ip = ip
            self.aviso.hide()
            self.start_view()
            self._set_online(True)
        else:
            self.aviso.set_text("Camera nao encontrada. Ela esta ligada?")
            self._set_online(False)
        self.update_ui()
        return False

    def _poll_online(self):
        def work():
            ok = False
            if self.ip:
                ok = os.system("ping -c1 -W1 %s >/dev/null 2>&1" % self.ip) == 0
            if not ok:
                ip = shell("source '%s' && cam_find_ip" % LIB)
                if ip:
                    self.ip = ip; ok = True
            GLib.idle_add(self._set_online, ok)
        threading.Thread(target=work, daemon=True).start()
        return True

    def _set_online(self, ok):
        ctx = self.dot.get_style_context()
        ctx.remove_class("dot_on"); ctx.remove_class("dot_off")
        ctx.add_class("dot_on" if ok else "dot_off")
        self.dot_txt.set_text("camera online" if ok else "camera offline")
        return False

    # --- processos -----------------------------------------------------------
    def _alive(self, key):
        p = self.procs.get(key)
        return p is not None and p.poll() is None

    def _spawn(self, key, args, env=None):
        log = open(os.path.join(RUNDIR, key + ".log"), "wb")
        e = dict(os.environ)
        if env:
            e.update(env)
        self.procs[key] = subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT,
                                           start_new_session=True, env=e)

    def _kill(self, key):
        p = self.procs.get(key)
        if p and p.poll() is None:
            try:
                os.killpg(os.getpgid(p.pid), signal.SIGTERM)
            except Exception:
                try:
                    p.terminate()
                except Exception:
                    pass
        self.procs[key] = None

    def start_view(self):
        if not self.ip:
            return
        self._kill("view")
        xid = self.video.get_window().get_xid()
        url = "rtsp://%s:554/onvif2" % self.ip
        self._spawn("view", [
            "mpv", "--wid=%d" % xid, "--rtsp-transport=udp", "--profile=low-latency",
            "--no-cache", "--untimed", "--no-osc", "--no-border", "--really-quiet",
            "--no-input-default-bindings", "--cursor-autohide=no", url])
        self.set_modo("ao vivo")
        self.update_ui()

    def toggle(self, key):
        if self._alive(key):
            self._kill(key)
            self.update_ui()
            return
        if not self.ip and key != "motion":
            self.set_modo("camera offline")
        if key == "webcam":
            self._spawn("webcam", [os.path.join(HERE, "camera-webcam.sh"), "main"])
        elif key == "record":
            self._spawn("record", [os.path.join(HERE, "camera-record.sh"), "main"])
        elif key == "motion":
            self._spawn("motion", [os.path.join(HERE, "camera-motion.sh"), "sub"],
                        env={"MOTION_CLIP": "1"})
        GLib.timeout_add(1500, self._check_started, key)
        self.update_ui()

    def _check_started(self, key):
        if not self._alive(key):
            tail = ""
            try:
                with open(os.path.join(RUNDIR, key + ".log")) as f:
                    tail = "".join(f.readlines()[-6:])
            except Exception:
                pass
            self.set_modo("%s nao iniciou" % key)
            if tail:
                self._msg_lateral(key, tail)
        self.update_ui()
        return False

    # --- paineis laterais ----------------------------------------------------
    def _clear_lateral(self):
        for c in self.lat_box.get_children():
            self.lat_box.remove(c)

    def _msg_lateral(self, titulo, texto):
        self.lat_titulo.set_text(titulo)
        self._clear_lateral()
        tv = Gtk.TextView(); tv.set_editable(False); tv.set_monospace(True)
        tv.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        tv.get_buffer().set_text(texto)
        tv.set_margin_start(10); tv.set_margin_end(10)
        self.lat_box.pack_start(tv, True, True, 0)
        self.lat_box.show_all()
        self.revealer.set_reveal_child(True)

    def panel_status(self):
        out = shell("'%s'" % os.path.join(HERE, "camera-status.sh"))
        self._msg_lateral("Status", out or "(sem resposta)")

    def panel_services(self):
        self.lat_titulo.set_text("Servicos")
        self._clear_lateral()
        est = shell("systemctl --user is-active novosistemacam-record.service 2>/dev/null")
        estm = shell("systemctl --user is-active novosistemacam-motion.service 2>/dev/null")
        lbl = Gtk.Label(label="gravador: %s    movimento: %s" % (est or "-", estm or "-"))
        lbl.get_style_context().add_class("modo"); lbl.set_margin_start(10)
        self.lat_box.pack_start(lbl, False, False, 4)
        def svc(rotulo, cmd):
            b = Gtk.Button(label=rotulo); b.get_style_context().add_class("acao")
            b.set_margin_start(10); b.set_margin_end(10)
            b.connect("clicked", lambda *_: (shell(cmd), self.panel_services()))
            self.lat_box.pack_start(b, False, False, 0)
        svc("Instalar servicos", "'%s' main" % os.path.join(HERE, "install-service.sh"))
        svc("Ligar gravador + retencao (boot)",
            "systemctl --user enable --now novosistemacam-record.service novosistemacam-retention.timer")
        svc("Ligar movimento (boot)",
            "systemctl --user enable --now novosistemacam-motion.service")
        svc("Desligar todos (boot)",
            "systemctl --user disable --now novosistemacam-record.service novosistemacam-retention.timer novosistemacam-motion.service")
        self.lat_box.show_all()
        self.revealer.set_reveal_child(True)

    def panel_manage(self):
        self.lat_titulo.set_text("Gravacoes")
        self._clear_lateral()
        store = Gtk.ListStore(str, str)
        for pasta in ("novos", "salvos", "lixeira"):
            d = os.path.join(REC_DIR, pasta)
            if os.path.isdir(d):
                for name in sorted(os.listdir(d)):
                    if os.path.isfile(os.path.join(d, name)):
                        store.append([pasta, name])
        tree = Gtk.TreeView(model=store)
        for i, col in enumerate(("Pasta", "Arquivo")):
            tree.append_column(Gtk.TreeViewColumn(col, Gtk.CellRendererText(), text=i))
        sc = Gtk.ScrolledWindow(); sc.set_min_content_height(260); sc.add(tree)
        self.lat_box.pack_start(sc, True, True, 0)

        def selected():
            model, it = tree.get_selection().get_selected()
            return (model[it][0], model[it][1]) if it else (None, None)

        def act(cmd_fmt, verb):
            pasta, name = selected()
            if not name:
                return
            shell("'%s' %s '%s'" % (os.path.join(HERE, "camera-manage.sh"), verb, name))
            self.panel_manage()

        def ver():
            pasta, name = selected()
            if name:
                self._spawn("play", ["mpv", os.path.join(REC_DIR, pasta, name)])

        linha = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        linha.set_margin_start(8); linha.set_margin_end(8)
        for rotulo, fn in (("Ver", ver),
                           ("Salvar", lambda: act(None, "save")),
                           ("Lixeira", lambda: act(None, "trash")),
                           ("Restaurar", lambda: act(None, "restore"))):
            b = Gtk.Button(label=rotulo); b.get_style_context().add_class("acao")
            b.connect("clicked", lambda _w, f=fn: f())
            linha.pack_start(b, True, True, 0)
        self.lat_box.pack_start(linha, False, False, 4)
        self.lat_box.show_all()
        self.revealer.set_reveal_child(True)

    def open_recordings(self):
        os.makedirs(REC_DIR, exist_ok=True)
        subprocess.Popen(["xdg-open", REC_DIR], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    # --- estado visual -------------------------------------------------------
    def set_modo(self, txt):
        self.modo.set_text(txt)

    def update_ui(self):
        for key, on_class in (("webcam", "on"), ("record", "rec"), ("motion", "on")):
            b = self.btn[key]
            ctx = b.get_style_context()
            base = {"webcam": "Webcam", "record": "Gravar", "motion": "Movimento"}[key]
            if self._alive(key):
                ctx.add_class(on_class)
                b.set_label(base + ": ligado")
            else:
                ctx.remove_class(on_class)
                b.set_label(base)
        modos = []
        if self._alive("webcam"): modos.append("webcam")
        if self._alive("record"): modos.append("gravando")
        if self._alive("motion"): modos.append("movimento")
        if self._alive("view") and not modos: modos.append("ao vivo")
        self.set_modo(", ".join(modos) if modos else "parado")

    def on_quit(self, *_):
        for k in list(self.procs):
            self._kill(k)
        Gtk.main_quit()


def main():
    win = Panel()
    win.show_all()
    win.aviso.show()
    Gtk.main()


if __name__ == "__main__":
    main()
