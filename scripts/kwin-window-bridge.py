#!/usr/bin/env python3
"""Puente liviano y orientado a eventos entre KWin 6 (Wayland) y WindowService.qml.

Usa org.kde.kwin.Scripting + callDBus para reportar ventanas abiertas en tiempo real
(sin polling) y ejecutar acciones (activar, minimizar, cerrar). Se limpia por completo
al recibir EOF en stdin, SIGTERM o SIGINT.
"""

import json
import os
import shutil
import signal
import sys
import tempfile

import gi

gi.require_version("Gio", "2.0")
gi.require_version("GLib", "2.0")
from gi.repository import Gio, GLib
try:
    gi.require_version("GLibUnix", "2.0")
    from gi.repository import GLibUnix
except Exception:
    GLibUnix = None

DBUS_NAME = "org.kde.miShellKDE.Windows"
DBUS_PATH = "/Windows"
DBUS_IFACE = "org.kde.miShellKDE.Windows"
WATCHER_SCRIPT_NAME = "mi-shell-kde-windows"

INTROSPECTION_XML = f"""
<node>
  <interface name="{DBUS_IFACE}">
    <method name="update">
      <arg type="s" name="payload" direction="in"/>
    </method>
  </interface>
</node>
"""

WATCHER_JS = f"""
(function () {{
    const connected = ({{}});

    function isTaskbarWindow(w) {{
        if (!w || w.specialWindow || w.skipTaskbar)
            return false;
        if (w.normalWindow)
            return true;
        return Boolean(w.caption && String(w.caption).length > 0);
    }}

    function snapshot() {{
        const list = workspace.windowList();
        const out = [];
        for (let i = 0; i < list.length; i++) {{
            const w = list[i];
            if (!isTaskbarWindow(w))
                continue;
            const id = String(w.internalId || "");
            if (!id)
                continue;
            out.push({{
                id: id,
                title: String(w.caption || ""),
                resourceClass: String(w.resourceClass || ""),
                resourceName: String(w.resourceName || ""),
                desktopFileName: String(w.desktopFileName || ""),
                active: Boolean(w.active),
                minimized: Boolean(w.minimized),
                pid: Number(w.pid || 0)
            }});
        }}
        callDBus("{DBUS_NAME}", "{DBUS_PATH}", "{DBUS_IFACE}", "update", JSON.stringify(out));
    }}

    function connectWindow(w) {{
        if (!w)
            return;
        const id = String(w.internalId || "");
        if (!id || connected[id])
            return;
        connected[id] = true;

        const signals = [
            "captionChanged",
            "minimizedChanged",
            "desktopFileNameChanged",
            "resourceClassChanged",
            "skipTaskbarChanged",
            "activeChanged"
        ];
        for (let i = 0; i < signals.length; i++) {{
            const sig = w[signals[i]];
            if (sig && typeof sig.connect === "function")
                sig.connect(snapshot);
        }}
    }}

    function onWindowAdded(w) {{
        connectWindow(w);
        snapshot();
    }}

    function onWindowRemoved(w) {{
        if (w) {{
            const id = String(w.internalId || "");
            if (id && connected[id])
                delete connected[id];
        }}
        snapshot();
    }}

    const existing = workspace.windowList();
    for (let i = 0; i < existing.length; i++)
        connectWindow(existing[i]);

    workspace.windowAdded.connect(onWindowAdded);
    workspace.windowRemoved.connect(onWindowRemoved);
    workspace.windowActivated.connect(snapshot);

    snapshot();
}})();
"""


class KWinWindowBridge:
    def __init__(self):
        self.loop = GLib.MainLoop()
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        self.tmpdir = tempfile.mkdtemp(prefix="mi-shell-kde-kwin-")
        self.watcher_path = os.path.join(self.tmpdir, "watcher.js")
        self.action_seq = 0
        self.pending_scripts = set()
        self.stdin_buf = b""
        self.closing = False

        node_info = Gio.DBusNodeInfo.new_for_xml(INTROSPECTION_XML)
        self.iface_info = node_info.interfaces[0]
        self.reg_id = self.bus.register_object(
            DBUS_PATH, self.iface_info, self._on_method_call, None, None
        )
        self.owner_id = Gio.bus_own_name_on_connection(
            self.bus,
            DBUS_NAME,
            Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT | Gio.BusNameOwnerFlags.REPLACE,
            self._on_name_acquired,
            self._on_name_lost,
        )

        GLib.io_add_watch(
            sys.stdin.fileno(),
            GLib.PRIORITY_DEFAULT,
            GLib.IOCondition.IN | GLib.IOCondition.HUP | GLib.IOCondition.ERR,
            self._on_stdin,
        )
        if GLibUnix is not None:
            GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self._on_signal)
            GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self._on_signal)
        else:
            GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self._on_signal)
            GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self._on_signal)

    def _emit(self, obj):
        try:
            sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
            sys.stdout.flush()
        except BrokenPipeError:
            self.shutdown()

    def _on_signal(self):
        self.shutdown()
        return False

    def _on_name_acquired(self, _conn, _name):
        self._start_watcher()

    def _on_name_lost(self, _conn, _name):
        if not self.closing:
            self._emit({"type": "status", "available": False})
            self.shutdown()

    def _on_method_call(self, _conn, _sender, _path, _iface, method, params, invocation):
        if method == "update":
            payload = params.unpack()[0]
            try:
                windows = json.loads(payload)
                if isinstance(windows, list):
                    self._emit({"type": "windows", "windows": windows})
            except Exception:
                pass
            invocation.return_value(None)
        else:
            invocation.return_dbus_error(
                "org.freedesktop.DBus.Error.UnknownMethod", f"Unknown method: {method}"
            )

    def _unload_script(self, script_name):
        try:
            self.bus.call_sync(
                "org.kde.KWin",
                "/Scripting",
                "org.kde.kwin.Scripting",
                "unloadScript",
                GLib.Variant("(s)", (script_name,)),
                None,
                Gio.DBusCallFlags.NONE,
                1500,
                None,
            )
        except Exception:
            pass

    def _load_and_start_script(self, path, script_name):
        self.bus.call_sync(
            "org.kde.KWin",
            "/Scripting",
            "org.kde.kwin.Scripting",
            "loadScript",
            GLib.Variant("(ss)", (path, script_name)),
            None,
            Gio.DBusCallFlags.NONE,
            1500,
            None,
        )
        self.bus.call_sync(
            "org.kde.KWin",
            "/Scripting",
            "org.kde.kwin.Scripting",
            "start",
            None,
            None,
            Gio.DBusCallFlags.NONE,
            1500,
            None,
        )

    def _start_watcher(self):
        try:
            with open(self.watcher_path, "w", encoding="utf-8") as fh:
                fh.write(WATCHER_JS)
            self._unload_script(WATCHER_SCRIPT_NAME)
            self._load_and_start_script(self.watcher_path, WATCHER_SCRIPT_NAME)
            self._emit({"type": "status", "available": True})
        except Exception:
            self._emit({"type": "status", "available": False})

    def _run_action_js(self, js_code):
        self.action_seq += 1
        script_name = f"mi-shell-kde-act-{os.getpid()}-{self.action_seq}"
        script_path = os.path.join(self.tmpdir, f"act-{self.action_seq}.js")
        try:
            with open(script_path, "w", encoding="utf-8") as fh:
                fh.write(js_code)
            self.pending_scripts.add(script_name)
            self._load_and_start_script(script_path, script_name)
        except Exception:
            self.pending_scripts.discard(script_name)
            try:
                if os.path.exists(script_path):
                    os.unlink(script_path)
            except OSError:
                pass
            return

        def cleanup():
            self.pending_scripts.discard(script_name)
            self._unload_script(script_name)
            try:
                if os.path.exists(script_path):
                    os.unlink(script_path)
            except OSError:
                pass
            return False

        GLib.timeout_add(300, cleanup)

    def _build_action_js(self, action, win_id=""):
        id_json = json.dumps(str(win_id))
        if action == "refresh":
            return f"""
(function () {{
    const list = workspace.windowList();
    const out = [];
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (!w || w.specialWindow || w.skipTaskbar)
            continue;
        if (!w.normalWindow && !(w.caption && String(w.caption).length > 0))
            continue;
        const id = String(w.internalId || "");
        if (!id)
            continue;
        out.push({{
            id: id,
            title: String(w.caption || ""),
            resourceClass: String(w.resourceClass || ""),
            resourceName: String(w.resourceName || ""),
            desktopFileName: String(w.desktopFileName || ""),
            active: Boolean(w.active),
            minimized: Boolean(w.minimized),
            pid: Number(w.pid || 0)
        }});
    }}
    callDBus("{DBUS_NAME}", "{DBUS_PATH}", "{DBUS_IFACE}", "update", JSON.stringify(out));
}})();
"""
        if action == "activate":
            return f"""
(function () {{
    const targetId = {id_json};
    const list = workspace.windowList();
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (String(w.internalId || "") !== targetId)
            continue;
        if (w.minimized)
            w.minimized = false;
        if (!w.onAllDesktops && w.desktops && w.desktops.length > 0)
            workspace.currentDesktop = w.desktops[0];
        workspace.activeWindow = w;
        break;
    }}
}})();
"""
        if action == "minimize":
            return f"""
(function () {{
    const targetId = {id_json};
    const list = workspace.windowList();
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (String(w.internalId || "") !== targetId)
            continue;
        w.minimized = true;
        break;
    }}
}})();
"""
        if action == "close":
            return f"""
(function () {{
    const targetId = {id_json};
    const list = workspace.windowList();
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (String(w.internalId || "") !== targetId)
            continue;
        w.closeWindow();
        break;
    }}
}})();
"""
        return ""

    def _handle_command(self, line):
        line = line.strip()
        if not line:
            return
        try:
            cmd = json.loads(line)
        except Exception:
            return
        if not isinstance(cmd, dict):
            return
        action = str(cmd.get("action", "")).strip()
        if action == "quit":
            self.shutdown()
            return
        if action == "restart_watcher":
            self._start_watcher()
            return
        js = self._build_action_js(action, cmd.get("id", ""))
        if js:
            self._run_action_js(js)

    def _on_stdin(self, fd, condition):
        if condition & GLib.IOCondition.IN:
            try:
                chunk = os.read(fd, 4096)
            except OSError:
                self.shutdown()
                return False
            if not chunk:
                self.shutdown()
                return False
            self.stdin_buf += chunk
            while b"\n" in self.stdin_buf:
                raw_line, self.stdin_buf = self.stdin_buf.split(b"\n", 1)
                self._handle_command(raw_line.decode("utf-8", errors="replace"))
        if condition & (GLib.IOCondition.HUP | GLib.IOCondition.ERR):
            self.shutdown()
            return False
        return True

    def shutdown(self):
        if self.closing:
            return
        self.closing = True
        self._unload_script(WATCHER_SCRIPT_NAME)
        for script_name in list(self.pending_scripts):
            self._unload_script(script_name)
        self.pending_scripts.clear()
        try:
            self.bus.unregister_object(self.reg_id)
        except Exception:
            pass
        try:
            Gio.bus_unown_name(self.owner_id)
        except Exception:
            pass
        shutil.rmtree(self.tmpdir, ignore_errors=True)
        if self.loop.is_running():
            self.loop.quit()

    def run(self):
        try:
            self.loop.run()
        finally:
            self.shutdown()


def main():
    bridge = KWinWindowBridge()
    bridge.run()


if __name__ == "__main__":
    main()
