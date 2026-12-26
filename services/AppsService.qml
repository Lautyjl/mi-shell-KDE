pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    // Lista procesada de aplicaciones reales (.desktop de sistema, usuario, Flatpak y AppImage)
    property var apps: []
    readonly property int count: apps.length

    readonly property var _categoryDefinitions: [
        { id: "all", label: "Todas", icon: "apps" },
        { id: "internet", label: "Internet", icon: "cat_internet" },
        { id: "games", label: "Juegos", icon: "cat_games" },
        { id: "development", label: "Desarrollo", icon: "cat_dev" },
        { id: "multimedia", label: "Multimedia", icon: "cat_media" },
        { id: "office", label: "Oficina", icon: "cat_office" },
        { id: "graphics", label: "Gráficos", icon: "cat_graphics" },
        { id: "system", label: "Sistema", icon: "cat_system" },
        { id: "utility", label: "Utilidades", icon: "cat_utility" }
    ]

    // Categorías reales que tienen al menos 1 app disponible (incluye siempre "Todas")
    readonly property var availableCategories: {
        const present = ({});
        const list = root.apps || [];
        for (let i = 0; i < list.length; i++) {
            const cid = list[i].categoryId;
            if (cid)
                present[cid] = true;
        }
        const out = [];
        for (let j = 0; j < root._categoryDefinitions.length; j++) {
            const def = root._categoryDefinitions[j];
            if (def.id === "all" || present[def.id])
                out.push(def);
        }
        return out;
    }

    // Caché del escaneo directo de ~/.local/share/applications/
    property var _userEntries: ({})
    property var _userHiddenIds: ({})
    property bool _shuttingDown: false

    readonly property string _userAppsDir: {
        const xdg = Quickshell.env("XDG_DATA_HOME");
        const base = (xdg && xdg.length > 0) ? xdg : (Quickshell.env("HOME") + "/.local/share");
        return base + "/applications";
    }

    readonly property string _scanUserScript:
        "import os, sys, json, glob, shutil\n" +
        "apps_dir = sys.argv[1]\n" +
        "home = os.path.expanduser('~')\n" +
        "icon_roots = [\n" +
        "    os.path.join(os.path.dirname(apps_dir), 'icons'),\n" +
        "    os.path.join(os.path.dirname(apps_dir), 'pixmaps'),\n" +
        "    os.path.join(home, '.icons'),\n" +
        "    '/usr/share/pixmaps',\n" +
        "]\n" +
        "def find_direct_icon(name):\n" +
        "    if not name:\n" +
        "        return ''\n" +
        "    if name.startswith('file://'):\n" +
        "        p = name[7:]\n" +
        "        return name if os.path.isfile(p) else ''\n" +
        "    if name.startswith('/'):\n" +
        "        return ('file://' + name) if os.path.isfile(name) else ''\n" +
        "    for r in icon_roots:\n" +
        "        if not os.path.isdir(r):\n" +
        "            continue\n" +
        "        for ext in ('', '.png', '.svg', '.xpm', '.ico'):\n" +
        "            cand = os.path.join(r, name + ext)\n" +
        "            if os.path.isfile(cand):\n" +
        "                return 'file://' + cand\n" +
        "    return ''\n" +
        "def try_exec_ok(val):\n" +
        "    if not val:\n" +
        "        return True\n" +
        "    val = os.path.expanduser(val.strip())\n" +
        "    if os.path.isabs(val):\n" +
        "        return os.path.isfile(val) and os.access(val, os.X_OK)\n" +
        "    return shutil.which(val) is not None\n" +
        "def parse_desktop(path):\n" +
        "    in_main = False\n" +
        "    data = {}\n" +
        "    try:\n" +
        "        with open(path, 'r', encoding='utf-8', errors='replace') as fh:\n" +
        "            for raw in fh:\n" +
        "                line = raw.strip()\n" +
        "                if not line or line.startswith('#'):\n" +
        "                    continue\n" +
        "                if line.startswith('[') and line.endswith(']'):\n" +
        "                    if in_main:\n" +
        "                        break\n" +
        "                    in_main = (line == '[Desktop Entry]')\n" +
        "                    continue\n" +
        "                if not in_main or '=' not in line:\n" +
        "                    continue\n" +
        "                k, v = line.split('=', 1)\n" +
        "                k = k.strip()\n" +
        "                v = v.strip()\n" +
        "                if k not in data:\n" +
        "                    data[k] = v\n" +
        "    except OSError:\n" +
        "        return None\n" +
        "    return data if data else None\n" +
        "entries = []\n" +
        "hidden = []\n" +
        "if os.path.isdir(apps_dir):\n" +
        "    for path in sorted(glob.glob(os.path.join(apps_dir, '**', '*.desktop'), recursive=True)):\n" +
        "        rel = os.path.relpath(path, apps_dir)\n" +
        "        if rel.startswith('wine' + os.sep):\n" +
        "            continue\n" +
        "        d = parse_desktop(path)\n" +
        "        if not d:\n" +
        "            continue\n" +
        "        desk_id = rel[:-8].replace(os.sep, '-')\n" +
        "        no_display = d.get('NoDisplay', '').lower() == 'true'\n" +
        "        is_hidden = d.get('Hidden', '').lower() == 'true'\n" +
        "        if no_display or is_hidden:\n" +
        "            hidden.append(desk_id)\n" +
        "            continue\n" +
        "        if d.get('Type', '') != 'Application':\n" +
        "            continue\n" +
        "        name = d.get('Name', '').strip()\n" +
        "        exec_str = d.get('Exec', '').strip()\n" +
        "        if not name or not exec_str:\n" +
        "            continue\n" +
        "        if not try_exec_ok(d.get('TryExec', '')):\n" +
        "            continue\n" +
        "        cats = [c for c in d.get('Categories', '').split(';') if c.strip()]\n" +
        "        kws = [k for k in d.get('Keywords', '').split(';') if k.strip()]\n" +
        "        icon_raw = d.get('Icon', '').strip()\n" +
        "        entries.append({\n" +
        "            'id': desk_id,\n" +
        "            'name': name,\n" +
        "            'genericName': d.get('GenericName', '').strip(),\n" +
        "            'comment': d.get('Comment', '').strip(),\n" +
        "            'execString': exec_str,\n" +
        "            'workingDirectory': d.get('Path', '').strip(),\n" +
        "            'runInTerminal': d.get('Terminal', '').lower() == 'true',\n" +
        "            'icon': icon_raw,\n" +
        "            'iconFile': find_direct_icon(icon_raw),\n" +
        "            'startupClass': d.get('StartupWMClass', '').strip(),\n" +
        "            'categories': cats,\n" +
        "            'keywords': kws,\n" +
        "            'desktopPath': path\n" +
        "        })\n" +
        "sys.stdout.write(json.dumps({'entries': entries, 'hidden': hidden}))\n"

    readonly property string _launchScript:
        "import os, re, shutil, subprocess, sys, time\n" +
        "exec_str = sys.argv[1]\n" +
        "work_dir = sys.argv[2] if len(sys.argv) > 2 else ''\n" +
        "app_id = sys.argv[3] if len(sys.argv) > 3 else ''\n" +
        "app_name = sys.argv[4] if len(sys.argv) > 4 else ''\n" +
        "run_in_terminal = (sys.argv[5] == '1') if len(sys.argv) > 5 else False\n" +
        "def split_desktop_exec(s):\n" +
        "    args = []\n" +
        "    buf = []\n" +
        "    in_double = False\n" +
        "    in_single = False\n" +
        "    has_token = False\n" +
        "    i = 0\n" +
        "    n = len(s)\n" +
        "    while i < n:\n" +
        "        ch = s[i]\n" +
        "        if in_double:\n" +
        "            if ch == '\\\\' and i + 1 < n:\n" +
        "                nxt = s[i + 1]\n" +
        "                buf.append(nxt if nxt in '\"`\\\\$' else ('\\\\' + nxt))\n" +
        "                i += 2\n" +
        "            elif ch == '\"':\n" +
        "                in_double = False\n" +
        "                i += 1\n" +
        "            else:\n" +
        "                buf.append(ch)\n" +
        "                i += 1\n" +
        "        elif in_single:\n" +
        "            if ch == \"'\":\n" +
        "                in_single = False\n" +
        "                i += 1\n" +
        "            else:\n" +
        "                buf.append(ch)\n" +
        "                i += 1\n" +
        "        else:\n" +
        "            if ch == '\\\\' and i + 1 < n:\n" +
        "                buf.append(s[i + 1])\n" +
        "                has_token = True\n" +
        "                i += 2\n" +
        "            elif ch == '\"':\n" +
        "                in_double = True\n" +
        "                has_token = True\n" +
        "                i += 1\n" +
        "            elif ch == \"'\":\n" +
        "                in_single = True\n" +
        "                has_token = True\n" +
        "                i += 1\n" +
        "            elif ch.isspace():\n" +
        "                if has_token:\n" +
        "                    args.append(''.join(buf))\n" +
        "                    buf = []\n" +
        "                    has_token = False\n" +
        "                i += 1\n" +
        "            else:\n" +
        "                buf.append(ch)\n" +
        "                has_token = True\n" +
        "                i += 1\n" +
        "    if has_token:\n" +
        "        args.append(''.join(buf))\n" +
        "    return args\n" +
        "def sanitize_unit_slug(raw):\n" +
        "    s = (raw or '').strip()\n" +
        "    if s.lower().endswith('.desktop'):\n" +
        "        s = s[:-8]\n" +
        "    s = re.sub(r'[^A-Za-z0-9_.]+', '-', s)\n" +
        "    s = re.sub(r'-+', '-', s).strip('-.')\n" +
        "    return (s[:64].rstrip('-.') or 'app')\n" +
        "def find_systemd_run():\n" +
        "    sr = shutil.which('systemd-run')\n" +
        "    if not sr:\n" +
        "        return None\n" +
        "    xdg_rt = os.environ.get('XDG_RUNTIME_DIR', '')\n" +
        "    dbus = os.environ.get('DBUS_SESSION_BUS_ADDRESS', '')\n" +
        "    has_sock = bool(xdg_rt and os.path.exists(os.path.join(xdg_rt, 'systemd', 'private')))\n" +
        "    if not dbus and not has_sock:\n" +
        "        return None\n" +
        "    return sr\n" +
        "def wrap_terminal(cmd):\n" +
        "    for term, args in (\n" +
        "        ('xdg-terminal-exec', []),\n" +
        "        ('konsole', ['-e']),\n" +
        "        ('kitty', ['--']),\n" +
        "        ('alacritty', ['-e']),\n" +
        "        ('xterm', ['-e']),\n" +
        "    ):\n" +
        "        tbin = shutil.which(term)\n" +
        "        if tbin:\n" +
        "            return [tbin] + args + cmd\n" +
        "    return cmd\n" +
        "tokens = split_desktop_exec(exec_str)\n" +
        "clean = []\n" +
        "field_codes = {'%f','%F','%u','%U','%d','%D','%n','%N','%i','%c','%k','%v','%m'}\n" +
        "for t in tokens:\n" +
        "    if t in field_codes:\n" +
        "        continue\n" +
        "    t = t.replace('%%', '\\x00PCT\\x00')\n" +
        "    t = re.sub(r'%[fFuUdDnNickvm]', '', t)\n" +
        "    t = t.replace('\\x00PCT\\x00', '%')\n" +
        "    if t:\n" +
        "        clean.append(t)\n" +
        "if not clean:\n" +
        "    sys.exit(0)\n" +
        "env = os.environ.copy()\n" +
        "env_pairs = []\n" +
        "env_assign = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*=')\n" +
        "if clean[0] in ('env', '/usr/bin/env'):\n" +
        "    idx = 1\n" +
        "    while idx < len(clean) and env_assign.match(clean[idx]):\n" +
        "        idx += 1\n" +
        "    if idx < len(clean) and not clean[idx].startswith('-'):\n" +
        "        env_pairs = clean[1:idx]\n" +
        "        clean = clean[idx:]\n" +
        "else:\n" +
        "    idx = 0\n" +
        "    while idx < len(clean) and env_assign.match(clean[idx]):\n" +
        "        idx += 1\n" +
        "    if idx > 0 and idx < len(clean):\n" +
        "        env_pairs = clean[:idx]\n" +
        "        clean = clean[idx:]\n" +
        "for kv in env_pairs:\n" +
        "    k, v = kv.split('=', 1)\n" +
        "    env[k] = v\n" +
        "if not clean:\n" +
        "    sys.exit(0)\n" +
        "clean[0] = os.path.expanduser(clean[0])\n" +
        "if run_in_terminal:\n" +
        "    clean = wrap_terminal(clean)\n" +
        "cwd = os.path.expanduser(work_dir.strip()) if work_dir else ''\n" +
        "if cwd and not os.path.isdir(cwd):\n" +
        "    cwd = ''\n" +
        "systemd_run = find_systemd_run()\n" +
        "if systemd_run:\n" +
        "    slug = sanitize_unit_slug(app_id or app_name or os.path.basename(clean[0]))\n" +
        "    unit = f'app-mi-shell-{slug}-{int(time.time() * 1000)}-{os.urandom(2).hex()}'\n" +
        "    desc = (app_name or slug).replace('\\n', ' ').replace('\\r', ' ').strip() or 'Application'\n" +
        "    launch_cmd = [\n" +
        "        systemd_run, '--user', '--scope', '--collect', '--quiet',\n" +
        "        '--slice=app.slice',\n" +
        "        f'--unit={unit}',\n" +
        "        f'--description={desc}',\n" +
        "    ]\n" +
        "    if cwd:\n" +
        "        launch_cmd.append(f'--working-directory={cwd}')\n" +
        "    for kv in env_pairs:\n" +
        "        launch_cmd.append(f'--setenv={kv}')\n" +
        "    launch_cmd.append('--')\n" +
        "    launch_cmd.extend(clean)\n" +
        "else:\n" +
        "    launch_cmd = clean\n" +
        "subprocess.Popen(launch_cmd, cwd=(cwd or None), env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)\n"

    Component.onCompleted: {
        root.rebuild();
        root.refreshUserDesktops();
    }

    Component.onDestruction: {
        root._shuttingDown = true;
        scanUserDesktopProcess.running = false;
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.rebuild();
            refreshDebounceTimer.restart();
        }
    }

    Timer {
        id: refreshDebounceTimer
        interval: 150
        repeat: false
        onTriggered: root.refreshUserDesktops()
    }

    Process {
        id: scanUserDesktopProcess
        command: ["python3", "-c", root._scanUserScript, root._userAppsDir]
        stdout: StdioCollector {
            onStreamFinished: root._applyUserScan(this.text)
        }
    }

    function _normalize(str) {
        if (!str)
            return "";
        return String(str)
            .toLowerCase()
            .normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "")
            .trim();
    }

    function _splitExecTokens(execStr) {
        const s = String(execStr || "");
        const args = [];
        let buf = "";
        let inDouble = false;
        let inSingle = false;
        let hasToken = false;
        for (let i = 0; i < s.length; i++) {
            const ch = s[i];
            if (inDouble) {
                if (ch === "\\" && i + 1 < s.length) {
                    const nxt = s[i + 1];
                    buf += (nxt === "\"" || nxt === "`" || nxt === "\\" || nxt === "$") ? nxt : ("\\" + nxt);
                    i++;
                } else if (ch === "\"") {
                    inDouble = false;
                } else {
                    buf += ch;
                }
            } else if (inSingle) {
                if (ch === "'")
                    inSingle = false;
                else
                    buf += ch;
            } else if (ch === "\\" && i + 1 < s.length) {
                buf += s[i + 1];
                hasToken = true;
                i++;
            } else if (ch === "\"") {
                inDouble = true;
                hasToken = true;
            } else if (ch === "'") {
                inSingle = true;
                hasToken = true;
            } else if (/\s/.test(ch)) {
                if (hasToken) {
                    args.push(buf);
                    buf = "";
                    hasToken = false;
                }
            } else {
                buf += ch;
                hasToken = true;
            }
        }
        if (hasToken)
            args.push(buf);
        return args;
    }

    function _extractExecBasename(execStr) {
        const tokens = root._splitExecTokens(execStr);
        const wrappers = {
            "env": true,
            "gamemoderun": true,
            "mangohud": true,
            "prime-run": true,
            "optirun": true,
            "primusrun": true,
            "flatpak": true,
            "run": true,
            "nice": true,
            "ionice": true
        };
        const envRe = /^[A-Za-z_][A-Za-z0-9_]*=/;

        for (let i = 0; i < tokens.length; i++) {
            const raw = String(tokens[i] || "").trim();
            if (raw.length === 0 || envRe.test(raw) || raw.startsWith("-") || raw.startsWith("%"))
                continue;
            const slash = raw.lastIndexOf("/");
            const base = (slash >= 0 ? raw.slice(slash + 1) : raw).toLowerCase();
            if (wrappers[base])
                continue;
            return base.endsWith(".appimage") ? base.slice(0, -9) : base;
        }
        return "";
    }

    function _isFlatpakEntry(execStr, commandArr) {
        const low = String(execStr || "").toLowerCase();
        if (low.indexOf("flatpak ") !== -1 || low.indexOf("/flatpak") !== -1)
            return true;
        const cmd = commandArr || [];
        if (cmd.length > 0) {
            const first = String(cmd[0] || "").toLowerCase();
            if (first === "flatpak" || first.endsWith("/flatpak"))
                return true;
        }
        return false;
    }

    function _isAppImageExec(execStr) {
        return String(execStr || "").toLowerCase().indexOf(".appimage") !== -1;
    }

    function _resolveIcon(iconName, directIconFile) {
        if (directIconFile && String(directIconFile).length > 0)
            return String(directIconFile);
        if (!iconName)
            return "";
        const raw = String(iconName).trim();
        if (raw.length === 0)
            return "";
        if (raw.startsWith("file://"))
            return raw;
        if (raw.startsWith("/"))
            return "file://" + raw;
        const resolved = Quickshell.iconPath(raw, true);
        return resolved ? String(resolved) : "";
    }

    function _applyUserScan(rawText) {
        const map = ({});
        const hiddenMap = ({});
        if (rawText && rawText.trim().length > 0) {
            try {
                const parsed = JSON.parse(rawText);
                const list = parsed && Array.isArray(parsed.entries) ? parsed.entries : [];
                const hidden = parsed && Array.isArray(parsed.hidden) ? parsed.hidden : [];
                for (let h = 0; h < hidden.length; h++)
                    hiddenMap[String(hidden[h])] = true;
                for (let i = 0; i < list.length; i++) {
                    const it = list[i];
                    if (it && it.id)
                        map[String(it.id)] = it;
                }
            } catch (err) {
                // Ignora JSON inválido sin romper el listado principal
            }
        }
        root._userEntries = map;
        root._userHiddenIds = hiddenMap;
        root.rebuild();
    }

    function refreshUserDesktops() {
        if (root._shuttingDown || scanUserDesktopProcess.running)
            return;
        scanUserDesktopProcess.running = true;
    }

    function refresh() {
        root.rebuild();
        root.refreshUserDesktops();
    }

    function _normalizeStringList(raw) {
        if (!raw)
            return [];
        const out = [];
        if (typeof raw === "string") {
            const parts = raw.split(";");
            for (let i = 0; i < parts.length; i++) {
                const s = String(parts[i] || "").trim();
                if (s.length > 0)
                    out.push(s);
            }
            return out;
        }
        if (Array.isArray(raw) || (typeof raw === "object" && typeof raw.length === "number")) {
            for (let i = 0; i < raw.length; i++) {
                const item = String(raw[i] || "").trim();
                if (item.length === 0)
                    continue;
                if (item.indexOf(";") !== -1) {
                    const sub = item.split(";");
                    for (let k = 0; k < sub.length; k++) {
                        const s = String(sub[k] || "").trim();
                        if (s.length > 0)
                            out.push(s);
                    }
                } else {
                    out.push(item);
                }
            }
        }
        return out;
    }

    function _resolveCategoryId(categoriesRaw) {
        const categoriesArr = root._normalizeStringList(categoriesRaw);
        if (categoriesArr.length === 0)
            return "utility";
        const map = {
            "network": "internet",
            "webbrowser": "internet",
            "email": "internet",
            "instantmessaging": "internet",
            "chat": "internet",
            "filetransfer": "internet",
            "remoteaccess": "internet",
            "p2p": "internet",
            "game": "games",
            "development": "development",
            "ide": "development",
            "debugger": "development",
            "revisioncontrol": "development",
            "audiovideo": "multimedia",
            "audio": "multimedia",
            "video": "multimedia",
            "music": "multimedia",
            "player": "multimedia",
            "office": "office",
            "wordprocessor": "office",
            "spreadsheet": "office",
            "presentation": "office",
            "calendar": "office",
            "contactmanagement": "office",
            "graphics": "graphics",
            "photography": "graphics",
            "2dgraphics": "graphics",
            "3dgraphics": "graphics",
            "vectorgraphics": "graphics",
            "rastergraphics": "graphics",
            "system": "system",
            "settings": "system",
            "desktopsettings": "system",
            "hardwaresettings": "system",
            "monitor": "system",
            "packagemanager": "system",
            "terminalemulator": "system",
            "utility": "utility",
            "accessibility": "utility",
            "education": "utility",
            "science": "utility",
            "archiving": "utility",
            "compression": "utility",
            "texteditor": "utility"
        };
        let fallbackUtility = false;
        for (let i = 0; i < categoriesArr.length; i++) {
            const cat = String(categoriesArr[i] || "").trim().toLowerCase();
            if (cat.length === 0)
                continue;
            const mapped = map[cat];
            if (mapped === "utility")
                fallbackUtility = true;
            else if (mapped)
                return mapped;
        }
        return fallbackUtility ? "utility" : "utility";
    }

    function _resolvePrimaryCategory(categoriesRaw) {
        const categoriesArr = root._normalizeStringList(categoriesRaw);
        if (categoriesArr.length === 0)
            return "";
        const map = {
            "development": "Desarrollo",
            "ide": "Desarrollo",
            "debugger": "Desarrollo",
            "revisioncontrol": "Desarrollo",
            "network": "Internet",
            "webbrowser": "Internet",
            "email": "Internet",
            "instantmessaging": "Comunicación",
            "chat": "Comunicación",
            "filetransfer": "Internet",
            "remoteaccess": "Internet",
            "p2p": "Internet",
            "office": "Oficina",
            "wordprocessor": "Oficina",
            "spreadsheet": "Oficina",
            "presentation": "Oficina",
            "calendar": "Oficina",
            "contactmanagement": "Oficina",
            "audiovideo": "Multimedia",
            "audio": "Multimedia",
            "video": "Multimedia",
            "music": "Multimedia",
            "player": "Multimedia",
            "graphics": "Gráficos",
            "photography": "Gráficos",
            "2dgraphics": "Gráficos",
            "3dgraphics": "Gráficos",
            "vectorgraphics": "Gráficos",
            "rastergraphics": "Gráficos",
            "game": "Juegos",
            "system": "Sistema",
            "terminalemulator": "Sistema",
            "packagemanager": "Sistema",
            "monitor": "Sistema",
            "settings": "Preferencias",
            "desktopsettings": "Preferencias",
            "hardwaresettings": "Preferencias",
            "education": "Educación",
            "science": "Ciencia",
            "utility": "Utilidades",
            "accessibility": "Accesibilidad",
            "archiving": "Utilidades",
            "compression": "Utilidades",
            "texteditor": "Utilidades"
        };
        let fallback = "";
        for (let i = 0; i < categoriesArr.length; i++) {
            const cat = String(categoriesArr[i] || "").trim().toLowerCase();
            if (cat.length === 0)
                continue;
            const mapped = map[cat];
            if (!mapped)
                continue;
            if (mapped === "Utilidades" || mapped === "Educación" || mapped === "Ciencia" || mapped === "Accesibilidad") {
                if (fallback.length === 0)
                    fallback = mapped;
            } else {
                return mapped;
            }
        }
        return fallback;
    }

    function _buildAppObject(data) {
        const id = String(data.id || "").trim();
        const name = String(data.name || "").trim();
        const genericName = String(data.genericName || "").trim();
        const comment = String(data.comment || "").trim();
        const execString = String(data.execString || "").trim();
        const workingDirectory = String(data.workingDirectory || "").trim();
        const startupClass = String(data.startupClass || "").trim();
        const keywordsArr = root._normalizeStringList(data.keywords);
        const categoriesArr = root._normalizeStringList(data.categories);
        const subtitle = comment.length > 0 ? comment : genericName;
        const isAppImage = root._isAppImageExec(execString);
        const execBasename = root._extractExecBasename(execString);
        const primaryCategory = root._resolvePrimaryCategory(categoriesArr);
        const categoryId = root._resolveCategoryId(categoriesArr);

        const searchBlob = root._normalize(
            genericName + " " +
            comment + " " +
            id + " " +
            startupClass + " " +
            execBasename + " " +
            (isAppImage ? "appimage " : "") +
            keywordsArr.join(" ") + " " +
            categoriesArr.join(" ")
        );

        return {
            entry: data.entry || null,
            id: id,
            name: name,
            nameNorm: root._normalize(name),
            subtitle: subtitle,
            iconSource: String(data.iconSource || ""),
            initial: name.charAt(0).toUpperCase(),
            isFlatpak: Boolean(data.isFlatpak),
            isAppImage: isAppImage,
            primaryCategory: primaryCategory,
            categoryId: categoryId,
            startupClass: startupClass,
            execBasename: execBasename,
            execString: execString,
            workingDirectory: workingDirectory,
            runInTerminal: Boolean(data.runInTerminal),
            searchBlob: searchBlob
        };
    }

    function rebuild() {
        const values = DesktopEntries.applications.values || [];
        const userMap = root._userEntries || ({});
        const hiddenMap = root._userHiddenIds || ({});
        const seenIds = ({});
        const list = [];

        // 1) Entradas provistas por Quickshell DesktopEntries (enriquecidas con metadatos de usuario)
        for (let i = 0; i < values.length; i++) {
            const entry = values[i];
            if (!entry || entry.noDisplay)
                continue;

            const name = String(entry.name || "").trim();
            if (name.length === 0)
                continue;

            const id = String(entry.id || name);
            if (hiddenMap[id] || seenIds[id])
                continue;
            seenIds[id] = true;

            const u = userMap[id] || null;
            const execString = (u && u.execString) ? u.execString : String(entry.execString || "");
            const workingDirectory = (u && u.workingDirectory) ? u.workingDirectory : String(entry.workingDirectory || "");
            const startupClass = String(entry.startupClass || (u ? u.startupClass : "") || "").trim();
            const iconName = String(entry.icon || (u ? u.icon : "") || "").trim();
            const directIconFile = (u && u.iconFile) ? u.iconFile : "";
            const runInTerminal = Boolean(entry.runInTerminal || (u && u.runInTerminal));

            const entryKeywords = root._normalizeStringList(entry.keywords);
            const entryCategories = root._normalizeStringList(entry.categories);
            const finalKeywords = entryKeywords.length > 0 ? entryKeywords : (u ? u.keywords : []);
            const finalCategories = entryCategories.length > 0 ? entryCategories : (u ? u.categories : []);

            list.push(root._buildAppObject({
                entry: entry,
                id: id,
                name: name,
                genericName: entry.genericName || (u ? u.genericName : ""),
                comment: entry.comment || (u ? u.comment : ""),
                execString: execString,
                workingDirectory: workingDirectory,
                startupClass: startupClass,
                keywords: finalKeywords,
                categories: finalCategories,
                iconSource: root._resolveIcon(iconName, directIconFile),
                isFlatpak: root._isFlatpakEntry(execString, entry.command || []),
                runInTerminal: runInTerminal
            }));
        }

        // 2) Respaldo: cualquier .desktop válido de ~/.local/share/applications/ ausente en DesktopEntries
        const userKeys = Object.keys(userMap);
        for (let j = 0; j < userKeys.length; j++) {
            const uid = userKeys[j];
            if (seenIds[uid])
                continue;
            const u = userMap[uid];
            if (!u || !u.name || !u.execString)
                continue;
            seenIds[uid] = true;

            list.push(root._buildAppObject({
                entry: null,
                id: uid,
                name: u.name,
                genericName: u.genericName || "",
                comment: u.comment || "",
                execString: u.execString,
                workingDirectory: u.workingDirectory || "",
                startupClass: u.startupClass || "",
                keywords: u.keywords || [],
                categories: u.categories || [],
                iconSource: root._resolveIcon(u.icon, u.iconFile),
                isFlatpak: root._isFlatpakEntry(u.execString, []),
                runInTerminal: Boolean(u.runInTerminal)
            }));
        }

        list.sort(function(a, b) {
            return a.name.localeCompare(b.name, "es", { sensitivity: "base" });
        });

        root.apps = list;
    }

    function _fuzzyScore(query, target) {
        if (!query || !target)
            return 0;
        let qi = 0;
        let firstHit = -1;
        let lastHit = -1;
        for (let ti = 0; ti < target.length && qi < query.length; ti++) {
            if (target.charCodeAt(ti) === query.charCodeAt(qi)) {
                if (firstHit === -1)
                    firstHit = ti;
                lastHit = ti;
                qi++;
            }
        }
        if (qi !== query.length)
            return 0;
        const span = lastHit - firstHit + 1;
        return Math.max(20, 120 - (span - query.length) * 4 - firstHit * 2);
    }

    function search(query) {
        return root.filter(query, "all", false);
    }

    function filter(query, categoryId, includeHidden) {
        const q = root._normalize(query);
        const cat = String(categoryId || "all");
        const showHidden = Boolean(includeHidden);

        const base = [];
        for (let i = 0; i < root.apps.length; i++) {
            const app = root.apps[i];
            if (!showHidden && Config.isHiddenApp(app.id))
                continue;
            if (cat !== "all" && app.categoryId !== cat)
                continue;
            base.push(app);
        }

        if (q.length === 0)
            return base;

        const results = [];
        for (let i = 0; i < base.length; i++) {
            const app = base[i];
            const n = app.nameNorm;
            let score = 0;

            if (n === q) {
                score = 1000;
            } else if (n.startsWith(q)) {
                score = 820 - Math.min(100, n.length - q.length);
            } else {
                const wordIdx = n.indexOf(" " + q);
                const dashIdx = n.indexOf("-" + q);
                if (wordIdx !== -1 || dashIdx !== -1) {
                    score = 620;
                } else {
                    const subIdx = n.indexOf(q);
                    if (subIdx !== -1) {
                        score = 460 - Math.min(80, subIdx * 2);
                    } else if (app.searchBlob.indexOf(q) !== -1) {
                        score = 260;
                    } else {
                        score = root._fuzzyScore(q, n);
                    }
                }
            }

            if (score > 0)
                results.push({ app: app, score: score });
        }

        results.sort(function(a, b) {
            if (b.score !== a.score)
                return b.score - a.score;
            return a.app.name.localeCompare(b.app.name, "es", { sensitivity: "base" });
        });

        const out = [];
        for (let j = 0; j < results.length; j++)
            out.push(results[j].app);
        return out;
    }

    function findById(desktopId) {
        if (!desktopId)
            return null;
        const raw = String(desktopId).trim();
        if (raw.length === 0)
            return null;
        const withoutExt = raw.endsWith(".desktop") ? raw.slice(0, -8) : raw;
        const withExt = withoutExt + ".desktop";
        const low = withoutExt.toLowerCase();
        const list = root.apps;

        // 1) Coincidencia exacta por id
        for (let i = 0; i < list.length; i++) {
            const id = list[i].id;
            if (id === raw || id === withoutExt || id === withExt)
                return list[i];
        }

        // 2) Coincidencia insensible a mayúsculas por id o startupClass
        for (let j = 0; j < list.length; j++) {
            const app = list[j];
            const aid = String(app.id || "").toLowerCase();
            if (aid === low || aid === raw.toLowerCase())
                return app;
            if (app.startupClass && app.startupClass.toLowerCase() === low)
                return app;
        }

        // 3) Respaldo con DesktopEntries.byId si no está en la lista filtrada
        const entry = DesktopEntries.byId(withoutExt) || DesktopEntries.byId(raw);
        if (!entry)
            return null;
        const name = String(entry.name || "").trim();
        if (name.length === 0)
            return null;
        const execString = String(entry.execString || "");
        return root._buildAppObject({
            entry: entry,
            id: String(entry.id || withoutExt),
            name: name,
            genericName: entry.genericName || "",
            comment: entry.comment || "",
            execString: execString,
            workingDirectory: entry.workingDirectory || "",
            startupClass: entry.startupClass || "",
            keywords: entry.keywords || [],
            categories: entry.categories || [],
            iconSource: root._resolveIcon(entry.icon, ""),
            isFlatpak: root._isFlatpakEntry(execString, entry.command || []),
            runInTerminal: Boolean(entry.runInTerminal)
        });
    }

    function launch(app) {
        if (!app)
            return;
        const execStr = String(app.execString || "").trim();
        if (execStr.length > 0) {
            // Lanza cada app en su propio scope systemd (app.slice) con fallback automático si systemd-run no está disponible
            Quickshell.execDetached([
                "python3", "-c", root._launchScript,
                execStr,
                String(app.workingDirectory || ""),
                String(app.id || ""),
                String(app.name || ""),
                app.runInTerminal ? "1" : "0"
            ]);
            return;
        }
        if (app.entry)
            app.entry.execute();
    }
}
