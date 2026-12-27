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
window { background: #0f1014; }
.titulo { font-size: 17px; font-weight: 800; color: #f4f5f7; }
.subtitulo { font-size: 12px; color: #8b909b; }
.pill { background: #22252e; color: #c7ccd6; border-radius: 999px;
        padding: 3px 12px; font-size: 12px; font-weight: 600; }
.online { color: #46d369; font-weight: 700; }
.offline { color: #e0483d; font-weight: 700; }
.video { background: #000000; }
.aviso { color: #c9ced6; font-size: 15px; background: rgba(0,0,0,0.65);
         border-radius: 10px; padding: 12px 18px; }
.barra { background: #14161c; border-top: 1px solid #262a34; padding: 10px 14px; }
.sep { background: #262a34; min-width: 1px; margin: 4px 8px; }
.tool { background: transparent; border: none; border-radius: 10px;
        padding: 7px 12px; margin: 0 2px; color: #cfd4de; }
.tool:hover { background: #20242e; color: #ffffff; }
.tool .toollabel { font-size: 11px; color: inherit; }
.on { background: #2f6fed; color: #ffffff; }
.on:hover { background: #3b79f0; color: #ffffff; }
.rec { background: #e0483d; color: #ffffff; }
.rec:hover { background: #ea5349; color: #ffffff; }
.lateral { background: #14161c; border-left: 1px solid #262a34; }
.latitulo { font-size: 14px; font-weight: 700; color: #f4f5f7; }
.xbtn { background: transparent; border: none; color: #9aa0ab; padding: 4px 10px; }
.xbtn:hover { background: #20242e; color: #ffffff; border-radius: 8px; }
.latbtn { background: #22252e; color: #e6e8ec; border: none; border-radius: 8px;
          padding: 8px 10px; margin: 2px 10px; }
.latbtn:hover { background: #2c303b; }
textview, textview text { background: #0f1014; color: #d7dbe2; font-family: monospace; }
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
        self.set_default_size(1024, 680)
        self.set_icon_name("camera-video")

        self.ip = None
        self.procs = {"view": None, "webcam": None, "record": None, "motion": None}
        self.btn = {}

        style = Gtk.CssProvider()
        style.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), style, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.add(root)
        root.pack_start(self._build_header(), False, False, 0)

        meio = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        root.pack_start(meio, True, True, 0)
        meio.pack_start(self._build_video(), True, True, 0)
        meio.pack_start(self._build_lateral(), False, False, 0)

        root.pack_start(self._build_barra(), False, False, 0)

        self._fs = False
        self.connect("destroy", self.on_quit)
        self.connect("key-press-event", self._on_key)
        self.video.connect("realize", lambda *_: self.boot())

    def _on_key(self, _w, ev):
        if ev.keyval == Gdk.KEY_F11:
            self.unfullscreen() if self._fs else self.fullscreen()
            self._fs = not self._fs
            return True
        if ev.keyval == Gdk.KEY_Escape and self._fs:
            self.unfullscreen(); self._fs = False
            return True
        return False

    # --- construcao da interface ---------------------------------------------
    def _build_header(self):
        head = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        head.set_margin_top(10); head.set_margin_bottom(10)
        head.set_margin_start(16); head.set_margin_end(16)

        tit = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        l1 = Gtk.Label(label="NovoSistemaCam", xalign=0); l1.get_style_context().add_class("titulo")
        l2 = Gtk.Label(label="Camera da garagem", xalign=0); l2.get_style_context().add_class("subtitulo")
        tit.pack_start(l1, False, False, 0); tit.pack_start(l2, False, False, 0)
        head.pack_start(tit, False, False, 0)

        self.modo = Gtk.Label(label="iniciando"); self.modo.get_style_context().add_class("pill")
        head.pack_start(self.modo, False, False, 10)

        self.online = Gtk.Label(label="●  procurando")
        self.online.get_style_context().add_class("offline")
        head.pack_end(self.online, False, False, 0)
        return head

    def _build_video(self):
        # Gtk.Socket (X11) como filho direto, para embutir o mpv de forma confiavel.
        # (Dentro de um Overlay o socket nao aceita a janela do mpv.)
        box = Gtk.Box(); box.get_style_context().add_class("video")
        self.video = Gtk.Socket()
        # Sem isto, o socket se autodestroi quando o mpv sai e o video nunca volta.
        self.video.connect("plug-removed", lambda *_: True)
        box.pack_start(self.video, True, True, 0)
        return box

    def _build_lateral(self):
        self.revealer = Gtk.Revealer()
        self.revealer.set_transition_type(Gtk.RevealerTransitionType.SLIDE_LEFT)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        box.get_style_context().add_class("lateral")
        box.set_size_request(380, -1)

        topo = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        topo.set_margin_top(10); topo.set_margin_start(12); topo.set_margin_end(8)
        self.lat_titulo = Gtk.Label(label="", xalign=0); self.lat_titulo.get_style_context().add_class("latitulo")
        topo.pack_start(self.lat_titulo, True, True, 0)
        fechar = Gtk.Button(); fechar.get_style_context().add_class("xbtn")
        fechar.set_image(Gtk.Image.new_from_icon_name("window-close-symbolic", Gtk.IconSize.BUTTON))
        fechar.set_always_show_image(True)
        fechar.connect("clicked", lambda *_: self.revealer.set_reveal_child(False))
        topo.pack_end(fechar, False, False, 0)
        box.pack_start(topo, False, False, 0)

        self.lat_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        sc = Gtk.ScrolledWindow(); sc.add(self.lat_box)
        box.pack_start(sc, True, True, 0)
        self.revealer.add(box)
        return self.revealer

    def _tool(self, key, icon, label, cb):
        b = Gtk.Button(); b.get_style_context().add_class("tool")
        col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
        img = Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.LARGE_TOOLBAR)
        img.set_pixel_size(22)
        lab = Gtk.Label(label=label); lab.get_style_context().add_class("toollabel")
        col.pack_start(img, False, False, 0); col.pack_start(lab, False, False, 0)
        b.add(col)
        b.connect("clicked", cb)
        self.btn[key] = b
        return b

    def _build_barra(self):
        barra = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=2)
        barra.get_style_context().add_class("barra")

        esq = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=2)
        esq.pack_start(self._tool("view", "video-display-symbolic", "Ao vivo",
                                  lambda *_: self.start_view()), False, False, 0)
        esq.pack_start(self._tool("webcam", "camera-web-symbolic", "Webcam",
                                  lambda *_: self.toggle("webcam")), False, False, 0)
        esq.pack_start(self._tool("record", "media-record-symbolic", "Gravar",
                                  lambda *_: self.toggle("record")), False, False, 0)
        esq.pack_start(self._tool("motion", "find-location-symbolic", "Movimento",
                                  lambda *_: self.toggle("motion")), False, False, 0)
        barra.pack_start(esq, False, False, 0)

        barra.pack_start(Gtk.Box(), True, True, 0)  # espaco flexivel no meio

        dir_ = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=2)
        dir_.pack_start(self._tool("refresh", "view-refresh-symbolic", "Atualizar",
                                   lambda *_: self.refresh()), False, False, 0)
        dir_.pack_start(self._tool("open", "folder-symbolic", "Gravacoes",
                                   lambda *_: self.open_recordings()), False, False, 0)
        dir_.pack_start(self._tool("manage", "view-list-symbolic", "Gerenciar",
                                   lambda *_: self.panel_manage()), False, False, 0)
        dir_.pack_start(self._tool("status", "dialog-information-symbolic", "Status",
                                   lambda *_: self.panel_status()), False, False, 0)
        dir_.pack_start(self._tool("svc", "emblem-system-symbolic", "Servicos",
                                   lambda *_: self.panel_services()), False, False, 0)
        barra.pack_start(dir_, False, False, 0)
        return barra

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
            self.start_view()
            self._set_online(True)
        else:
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
        ctx = self.online.get_style_context()
        ctx.remove_class("online"); ctx.remove_class("offline")
        ctx.add_class("online" if ok else "offline")
        self.online.set_text("●  online" if ok else "●  offline")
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
        if not self.video.get_realized():
            self.video.realize()
        wid = self.video.get_id()
        if not wid:
            # a janela X do socket ainda nao existe: tenta de novo em instantes
            self._view_tries = getattr(self, "_view_tries", 0) + 1
            if self._view_tries <= 25:
                GLib.timeout_add(200, self.start_view)
            return
        self._view_tries = 0
        self._kill("view")
        url = "rtsp://%s:554/onvif2" % self.ip
        # Forca o mpv no X11 (o --wid e X11); sem isso ele abre janela propria no Wayland.
        env = dict(os.environ)
        env.pop("WAYLAND_DISPLAY", None)
        env.setdefault("DISPLAY", ":0")
        log = open(os.path.join(RUNDIR, "view.log"), "wb")
        self.procs["view"] = subprocess.Popen([
            "mpv", "--wid=%d" % wid, "--gpu-context=x11egl", "--rtsp-transport=udp",
            "--profile=low-latency", "--no-cache", "--untimed", "--no-osc", "--no-border",
            "--no-input-default-bindings", "--cursor-autohide=no", "--msg-level=all=error", url],
            stdout=log, stderr=subprocess.STDOUT, start_new_session=True, env=env)
        self.update_ui()

    def refresh(self):
        # Religa tudo: util se algo travou ou se a camera trocou de IP.
        self._kill("view")
        self.modo.set_text("atualizando")
        threading.Thread(target=self._discover, daemon=True).start()

    def _webcam_ready(self):
        return "NovoSistemaCam" in shell("v4l2-ctl --list-devices 2>/dev/null")

    def _ensure_webcam(self):
        # A webcam virtual depende do modulo v4l2loopback. Se nao estiver pronto,
        # oferece carregar na hora (pede senha uma vez, via pkexec).
        if self._webcam_ready():
            return True
        d = Gtk.MessageDialog(transient_for=self, modal=True,
                              message_type=Gtk.MessageType.QUESTION,
                              buttons=Gtk.ButtonsType.YES_NO,
                              text="A webcam virtual precisa carregar um modulo do sistema.")
        d.format_secondary_text("Isso pede a sua senha uma vez. Carregar agora?")
        resp = d.run(); d.destroy()
        if resp != Gtk.ResponseType.YES:
            return False
        rc = subprocess.call(["pkexec", "modprobe", "v4l2loopback",
                              "card_label=NovoSistemaCam", "exclusive_caps=1"])
        if rc != 0 or not self._webcam_ready():
            self._msg_lateral("Webcam", "Nao consegui preparar a webcam virtual.\n\n"
                              "Se faltar o modulo, instale uma vez:\n"
                              "sudo apt install -y v4l2loopback-dkms v4l-utils")
            return False
        return True

    def toggle(self, key):
        if self._alive(key):
            self._kill(key)
            self.update_ui()
            return
        if key == "webcam":
            if not self._ensure_webcam():
                self.update_ui()
                return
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
            self._msg_lateral("%s nao iniciou" % key, tail or "Sem detalhes no log.")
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
        tv.set_margin_start(12); tv.set_margin_end(12)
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
        lbl = Gtk.Label(label="gravador: %s    movimento: %s" % (est or "-", estm or "-"), xalign=0)
        lbl.get_style_context().add_class("subtitulo")
        lbl.set_margin_start(12); lbl.set_margin_top(4); lbl.set_margin_bottom(4)
        self.lat_box.pack_start(lbl, False, False, 0)

        def svc(rotulo, cmd):
            b = Gtk.Button(label=rotulo); b.get_style_context().add_class("latbtn")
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
        sc = Gtk.ScrolledWindow(); sc.set_min_content_height(300); sc.add(tree)
        sc.set_margin_start(10); sc.set_margin_end(10)
        self.lat_box.pack_start(sc, True, True, 0)

        def selected():
            model, it = tree.get_selection().get_selected()
            return (model[it][0], model[it][1]) if it else (None, None)

        def act(verb):
            pasta, name = selected()
            if not name:
                return
            shell("'%s' %s '%s'" % (os.path.join(HERE, "camera-manage.sh"), verb, name))
            self.panel_manage()

        def ver():
            pasta, name = selected()
            if name:
                self._spawn("play", ["mpv", os.path.join(REC_DIR, pasta, name)])

        linha = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4, homogeneous=True)
        linha.set_margin_start(10); linha.set_margin_end(10); linha.set_margin_bottom(6)
        for rotulo, fn in (("Ver", ver),
                           ("Salvar", lambda: act("save")),
                           ("Lixeira", lambda: act("trash")),
                           ("Restaurar", lambda: act("restore"))):
            b = Gtk.Button(label=rotulo); b.get_style_context().add_class("latbtn")
            b.connect("clicked", lambda _w, f=fn: f())
            linha.pack_start(b, True, True, 0)
        self.lat_box.pack_start(linha, False, False, 0)
        self.lat_box.show_all()
        self.revealer.set_reveal_child(True)

    def open_recordings(self):
        os.makedirs(REC_DIR, exist_ok=True)
        subprocess.Popen(["xdg-open", REC_DIR], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    # --- estado visual -------------------------------------------------------
    def update_ui(self):
        for key, on_class in (("webcam", "on"), ("record", "rec"), ("motion", "on")):
            ctx = self.btn[key].get_style_context()
            if self._alive(key):
                ctx.add_class(on_class)
            else:
                ctx.remove_class(on_class)
        modos = []
        if self._alive("webcam"): modos.append("webcam")
        if self._alive("record"): modos.append("gravando")
        if self._alive("motion"): modos.append("movimento")
        if self._alive("view") and not modos: modos.append("ao vivo")
        if not modos:
            modos.append("offline" if not self.ip else "parado")
        self.modo.set_text("  ".join(modos))

    def on_quit(self, *_):
        for k in list(self.procs):
            self._kill(k)
        Gtk.main_quit()


def main():
    win = Panel()
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
