pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    readonly property string configBase: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        return (xdg && xdg.length > 0) ? xdg : (Quickshell.env("HOME") + "/.config");
    }
    readonly property string cacheBase: {
        const xdg = Quickshell.env("XDG_CACHE_HOME");
        return (xdg && xdg.length > 0) ? xdg : (Quickshell.env("HOME") + "/.cache");
    }
    readonly property string homeDir: String(Quickshell.env("HOME") || "")
    readonly property string appletsRcPath: root.configBase + "/plasma-org.kde.plasma.desktop-appletsrc"
    readonly property string thumbsDir: root.cacheBase + "/mi-shell-KDE/wallpaper-thumbs"

    // Lista de fondos detectados:
    // [{ path, name, type: "video"|"image", thumbPath, folder, size, isActive }]
    property var items: []
    property var scannedDirs: []
    property string currentPath: ""
    property string currentType: ""
    property bool scanning: false
    property bool applying: false
    property string applyingPath: ""
    property string errorMessage: ""
    property int thumbsGenerated: 0
    property bool _pendingRescan: false

    signal wallpaperApplied(string path, string name)

    readonly property string _scanScript: [
        "import hashlib, json, os, re, shutil, subprocess, sys, urllib.parse",
        "",
        "appletsrc = sys.argv[1]",
        "thumbs_dir = sys.argv[2]",
        "home_dir = sys.argv[3]",
        "configured_raw = sys.argv[4]",
        "",
        "VIDEO_EXTS = ('.mp4', '.webm', '.mkv')",
        "IMAGE_EXTS = ('.jpg', '.jpeg', '.png', '.webp')",
        "THUMB_W, THUMB_H = 320, 180",
        "",
        "os.makedirs(thumbs_dir, exist_ok=True)",
        "has_ffmpeg = shutil.which('ffmpeg') is not None",
        "try:",
        "    from PIL import Image, ImageOps",
        "    has_pil = True",
        "except Exception:",
        "    has_pil = False",
        "",
        "def decode_uri(raw):",
        "    s = (raw or '').strip()",
        "    if not s:",
        "        return ''",
        "    if s.startswith('file://'):",
        "        return urllib.parse.unquote(urllib.parse.urlparse(s).path)",
        "    return s",
        "",
        "def expand_dir(p):",
        "    s = str(p or '').strip()",
        "    if not s or '\\n' in s or '\\r' in s:",
        "        return ''",
        "    s = decode_uri(s)",
        "    if not s:",
        "        return ''",
        "    if s.startswith('~/'):",
        "        s = os.path.join(home_dir, s[2:])",
        "    elif s == '~':",
        "        s = home_dir",
        "    return os.path.normpath(s)",
        "",
        "def parse_ini(path):",
        "    sections = {}",
        "    if not os.path.isfile(path):",
        "        return sections",
        "    current = ''",
        "    with open(path, 'r', encoding='utf-8', errors='replace') as f:",
        "        for raw in f:",
        "            line = raw.strip()",
        "            if not line or line.startswith('#') or line.startswith(';'):",
        "                continue",
        "            if line.startswith('[') and line.endswith(']'):",
        "                current = line[1:-1].strip()",
        "                sections.setdefault(current, {})",
        "                continue",
        "            if '=' in line and current:",
        "                k, v = line.split('=', 1)",
        "                sections[current][k.strip()] = v.strip()",
        "    return sections",
        "",
        "def detect_active(sections):",
        "    active_path = ''",
        "    active_type = ''",
        "    video_dir = ''",
        "    containments = []",
        "    for sec, data in sections.items():",
        "        m = re.match(r'^Containments\\]\\[(\\d+)$', sec)",
        "        if not m:",
        "            continue",
        "        wp_plugin = data.get('wallpaperplugin', '').strip()",
        "        if not wp_plugin:",
        "            continue",
        "        last_screen = data.get('lastScreen', '').strip()",
        "        prio = 0 if last_screen == '0' else 1",
        "        containments.append((prio, int(m.group(1)), m.group(1), wp_plugin))",
        "    containments.sort()",
        "    for _, _, cid, wp_plugin in containments:",
        "        vgen = sections.get(f'Containments][{cid}][Wallpaper][luisbocanegra.smart.video.wallpaper.reborn][General', {})",
        "        if vgen and not video_dir:",
        "            raw_urls = vgen.get('VideoUrls', '')",
        "            cand = ''",
        "            if raw_urls:",
        "                try:",
        "                    arr = json.loads(raw_urls)",
        "                    if isinstance(arr, list):",
        "                        for item in arr:",
        "                            if isinstance(item, dict):",
        "                                fn = decode_uri(str(item.get('filename', '')))",
        "                                if fn:",
        "                                    cand = fn",
        "                                    break",
        "                except Exception:",
        "                    pass",
        "            if not cand:",
        "                cand = decode_uri(vgen.get('LastVideo', ''))",
        "            if cand:",
        "                d = os.path.dirname(cand)",
        "                if os.path.isdir(d):",
        "                    video_dir = d",
        "        if active_path:",
        "            continue",
        "        if wp_plugin == 'luisbocanegra.smart.video.wallpaper.reborn':",
        "            raw_urls = vgen.get('VideoUrls', '')",
        "            vp = ''",
        "            if raw_urls:",
        "                try:",
        "                    arr = json.loads(raw_urls)",
        "                    if isinstance(arr, list):",
        "                        for item in arr:",
        "                            if isinstance(item, dict) and item.get('enabled', True) is not False:",
        "                                fn = decode_uri(str(item.get('filename', '')))",
        "                                if fn:",
        "                                    vp = fn",
        "                                    break",
        "                except Exception:",
        "                    pass",
        "            if not vp:",
        "                vp = decode_uri(vgen.get('LastVideo', ''))",
        "            if vp:",
        "                active_path = os.path.normpath(vp)",
        "                active_type = 'video'",
        "        elif wp_plugin in ('org.kde.image', 'org.kde.slideshow'):",
        "            igen = sections.get(f'Containments][{cid}][Wallpaper][{wp_plugin}][General', {})",
        "            ip = decode_uri(igen.get('Image', ''))",
        "            if ip:",
        "                active_path = os.path.normpath(ip)",
        "                active_type = 'image'",
        "    return active_path, active_type, video_dir",
        "",
        "def make_thumb_path(path, st):",
        "    key = f'{path}|{st.st_mtime_ns}|{st.st_size}'.encode('utf-8', 'replace')",
        "    digest = hashlib.sha1(key).hexdigest()[:20]",
        "    return os.path.join(thumbs_dir, f'{digest}.jpg')",
        "",
        "def ensure_video_thumb(video_path, out_path):",
        "    if os.path.isfile(out_path) and os.path.getsize(out_path) > 0:",
        "        return False",
        "    if not has_ffmpeg:",
        "        return False",
        "    vf = f'scale={THUMB_W}:{THUMB_H}:force_original_aspect_ratio=increase,crop={THUMB_W}:{THUMB_H}'",
        "    for ts in ('1', '0'):",
        "        try:",
        "            if os.path.exists(out_path):",
        "                os.remove(out_path)",
        "        except OSError:",
        "            pass",
        "        proc = subprocess.run(",
        "            ['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error', '-ss', ts, '-i', video_path, '-frames:v', '1', '-vf', vf, '-q:v', '4', out_path],",
        "            stdout=subprocess.DEVNULL,",
        "            stderr=subprocess.DEVNULL,",
        "            timeout=15",
        "        )",
        "        if proc.returncode == 0 and os.path.isfile(out_path) and os.path.getsize(out_path) > 0:",
        "            return True",
        "    return False",
        "",
        "def ensure_image_thumb(img_path, out_path):",
        "    if os.path.isfile(out_path) and os.path.getsize(out_path) > 0:",
        "        return False",
        "    if not has_pil:",
        "        return False",
        "    try:",
        "        with Image.open(img_path) as im:",
        "            im = ImageOps.exif_transpose(im).convert('RGB')",
        "            im = ImageOps.fit(im, (THUMB_W, THUMB_H), method=Image.Resampling.LANCZOS)",
        "            im.save(out_path, format='JPEG', quality=82, optimize=True)",
        "            return True",
        "    except Exception:",
        "        return False",
        "",
        "sections = parse_ini(appletsrc)",
        "active_path, active_type, detected_video_dir = detect_active(sections)",
        "",
        "try:",
        "    configured = json.loads(configured_raw)",
        "    if not isinstance(configured, list):",
        "        configured = []",
        "except Exception:",
        "    configured = []",
        "",
        "dirs = []",
        "seen_dirs = set()",
        "candidates = []",
        "if detected_video_dir:",
        "    candidates.append(detected_video_dir)",
        "candidates.extend(configured)",
        "if not candidates:",
        "    candidates.extend([os.path.join(home_dir, 'Vídeos', 'fondos animados'), os.path.join(home_dir, 'Imágenes')])",
        "",
        "for raw in candidates:",
        "    d = expand_dir(raw)",
        "    if d and d not in seen_dirs and os.path.isdir(d):",
        "        seen_dirs.add(d)",
        "        dirs.append(d)",
        "",
        "items = []",
        "seen_files = set()",
        "generated = 0",
        "",
        "for folder in dirs:",
        "    try:",
        "        names = sorted(os.listdir(folder), key=lambda x: x.lower())",
        "    except OSError:",
        "        continue",
        "    for name in names:",
        "        if name.startswith('.'):",
        "            continue",
        "        full = os.path.normpath(os.path.join(folder, name))",
        "        if full in seen_files or not os.path.isfile(full):",
        "            continue",
        "        ext = os.path.splitext(name)[1].lower()",
        "        if ext in VIDEO_EXTS:",
        "            kind = 'video'",
        "        elif ext in IMAGE_EXTS:",
        "            kind = 'image'",
        "        else:",
        "            continue",
        "        try:",
        "            st = os.stat(full)",
        "        except OSError:",
        "            continue",
        "        seen_files.add(full)",
        "        thumb_path = make_thumb_path(full, st)",
        "        if kind == 'video':",
        "            if ensure_video_thumb(full, thumb_path):",
        "                generated += 1",
        "        else:",
        "            if ensure_image_thumb(full, thumb_path):",
        "                generated += 1",
        "        thumb_url = f'file://{thumb_path}' if os.path.isfile(thumb_path) and os.path.getsize(thumb_path) > 0 else (f'file://{full}' if kind == 'image' else '')",
        "        items.append({",
        "            'path': full,",
        "            'name': os.path.splitext(name)[0],",
        "            'fileName': name,",
        "            'type': kind,",
        "            'thumbUrl': thumb_url,",
        "            'folder': folder,",
        "            'size': st.st_size,",
        "            'isActive': (full == active_path)",
        "        })",
        "",
        "# Ordenar: videos primero, luego imágenes (manteniendo orden alfabético)",
        "items.sort(key=lambda x: (0 if x['type'] == 'video' else 1, x['fileName'].lower()))",
        "",
        "print(json.dumps({",
        "    'ok': True,",
        "    'currentPath': active_path,",
        "    'currentType': active_type,",
        "    'dirs': dirs,",
        "    'generated': generated,",
        "    'items': items",
        "}, ensure_ascii=False))"
    ].join("\n")

    readonly property string _applyScript: [
        "import json, subprocess, sys",
        "",
        "path = sys.argv[1]",
        "kind = sys.argv[2]",
        "target_url = 'file://' + path",
        "url_js = json.dumps(target_url, ensure_ascii=False)",
        "",
        "if kind == 'video':",
        "    video_arr = [{",
        "        'filename': target_url,",
        "        'enabled': True,",
        "        'duration': 0,",
        "        'customDuration': 0,",
        "        'playbackRate': 0,",
        "        'alternativePlaybackRate': 0,",
        "        'loop': False,",
        "        'dayNightPhase': 4",
        "    }]",
        "    video_urls_js = json.dumps(json.dumps(video_arr, ensure_ascii=False, separators=(',', ':')), ensure_ascii=False)",
        "    plasma_js = (",
        "        'var allDesktops = desktops();\\n'",
        "        'for (var i = 0; i < allDesktops.length; i++) {\\n'",
        "        '  var d = allDesktops[i];\\n'",
        "        '  if (d.screen < 0 || (allDesktops.length > 1 && d.screen !== 0)) continue;\\n'",
        "        '  d.wallpaperPlugin = \"luisbocanegra.smart.video.wallpaper.reborn\";\\n'",
        "        '  d.currentConfigGroup = [\"Wallpaper\", \"luisbocanegra.smart.video.wallpaper.reborn\", \"General\"];\\n'",
        "        f'  d.writeConfig(\"VideoUrls\", {video_urls_js});\\n'",
        "        f'  d.writeConfig(\"LastVideo\", {url_js});\\n'",
        "        '  d.writeConfig(\"LastVideoPosition\", 0);\\n'",
        "        '  if (typeof d.reloadConfig === \"function\") d.reloadConfig();\\n'",
        "        '}'",
        "    )",
        "else:",
        "    plasma_js = (",
        "        'var allDesktops = desktops();\\n'",
        "        'for (var i = 0; i < allDesktops.length; i++) {\\n'",
        "        '  var d = allDesktops[i];\\n'",
        "        '  if (d.screen < 0 || (allDesktops.length > 1 && d.screen !== 0)) continue;\\n'",
        "        '  d.wallpaperPlugin = \"org.kde.image\";\\n'",
        "        '  d.currentConfigGroup = [\"Wallpaper\", \"org.kde.image\", \"General\"];\\n'",
        "        f'  d.writeConfig(\"Image\", {url_js});\\n'",
        "        '  if (typeof d.reloadConfig === \"function\") d.reloadConfig();\\n'",
        "        '}'",
        "    )",
        "",
        "proc = subprocess.run(",
        "    ['qdbus-qt6', 'org.kde.plasmashell', '/PlasmaShell', 'org.kde.PlasmaShell.evaluateScript', plasma_js],",
        "    stdout=subprocess.PIPE,",
        "    stderr=subprocess.PIPE,",
        "    text=True,",
        "    timeout=10",
        ")",
        "if proc.returncode != 0:",
        "    err = (proc.stderr or proc.stdout or 'Error al ejecutar qdbus-qt6').strip()",
        "    print(json.dumps({'ok': False, 'error': err}, ensure_ascii=False))",
        "else:",
        "    print(json.dumps({'ok': True, 'path': path, 'type': kind}, ensure_ascii=False))"
    ].join("\n")

    Process {
        id: scanProcess
        stdout: StdioCollector {
            onStreamFinished: root._handleScanResult(this.text)
        }
        onExited: function() {
            root.scanning = false;
            if (root._pendingRescan) {
                root._pendingRescan = false;
                root.refresh();
            }
        }
    }

    Process {
        id: applyProcess
        stdout: StdioCollector {
            onStreamFinished: root._handleApplyResult(this.text)
        }
        onExited: function() {
            root.applying = false;
        }
    }

    Timer {
        id: themeSyncTimer
        interval: 650
        repeat: false
        onTriggered: {
            // Reanaliza el fondo recién aplicado solo si la paleta "dynamic" está activa
            if (Config.colorPreset === "dynamic")
                WallpaperThemeService.refresh(true);
        }
    }

    function refresh() {
        if (scanProcess.running) {
            root._pendingRescan = true;
            return;
        }
        root.scanning = true;
        root.errorMessage = "";
        scanProcess.command = [
            "python3",
            "-c",
            root._scanScript,
            root.appletsRcPath,
            root.thumbsDir,
            root.homeDir,
            JSON.stringify(Config.wallpaperDirectories || [])
        ];
        scanProcess.running = true;
    }

    function _normalizeText(raw) {
        return String(raw || "")
            .normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "")
            .toLowerCase()
            .trim();
    }

    function filter(typeFilter, query) {
        const mode = String(typeFilter || "all");
        const q = root._normalizeText(query);
        const list = root.items || [];
        if (mode === "all" && q.length === 0)
            return list;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (mode !== "all" && it.type !== mode)
                continue;
            if (q.length > 0) {
                const hayName = root._normalizeText(it.name);
                const hayFile = root._normalizeText(it.fileName);
                if (hayName.indexOf(q) === -1 && hayFile.indexOf(q) === -1)
                    continue;
            }
            out.push(it);
        }
        return out;
    }

    function applyWallpaper(item) {
        if (!item || !item.path || !item.type || applyProcess.running)
            return;
        root.applying = true;
        root.applyingPath = String(item.path);
        root.errorMessage = "";
        applyProcess.command = [
            "python3",
            "-c",
            root._applyScript,
            String(item.path),
            String(item.type)
        ];
        applyProcess.running = true;
    }

    function _updateActiveFlags(activePath) {
        const list = root.items || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            next.push({
                path: it.path,
                name: it.name,
                fileName: it.fileName,
                type: it.type,
                thumbUrl: it.thumbUrl,
                folder: it.folder,
                size: it.size,
                isActive: (it.path === activePath)
            });
        }
        root.items = next;
    }

    function _handleScanResult(rawText) {
        const text = String(rawText || "").trim();
        if (text.length === 0) {
            root.errorMessage = "Sin respuesta al escanear fondos.";
            return;
        }
        try {
            const data = JSON.parse(text);
            if (!data || !data.ok) {
                root.errorMessage = String((data && data.error) || "No se pudieron escanear los fondos.");
                return;
            }
            root.currentPath = String(data.currentPath || "");
            root.currentType = String(data.currentType || "");
            root.scannedDirs = Array.isArray(data.dirs) ? data.dirs : [];
            root.thumbsGenerated = Number(data.generated || 0);
            root.items = Array.isArray(data.items) ? data.items : [];
            root.errorMessage = "";
        } catch (err) {
            root.errorMessage = "Respuesta inválida del escáner de fondos.";
        }
    }

    function _handleApplyResult(rawText) {
        const text = String(rawText || "").trim();
        const target = root.applyingPath;
        root.applyingPath = "";
        if (text.length === 0) {
            root.errorMessage = "Sin respuesta al aplicar el fondo.";
            return;
        }
        try {
            const data = JSON.parse(text);
            if (!data || !data.ok) {
                root.errorMessage = String((data && data.error) || "No se pudo aplicar el fondo.");
                return;
            }
            root.currentPath = String(data.path || target);
            root.currentType = String(data.type || "");
            root._updateActiveFlags(root.currentPath);
            root.errorMessage = "";
            let appliedName = "";
            const list = root.items || [];
            for (let i = 0; i < list.length; i++) {
                if (list[i].path === root.currentPath) {
                    appliedName = String(list[i].name || list[i].fileName || "");
                    break;
                }
            }
            root.wallpaperApplied(root.currentPath, appliedName);
            // Actualiza inmediatamente la paleta dinámica (si está activa)
            if (Config.colorPreset === "dynamic")
                themeSyncTimer.restart();
        } catch (err) {
            root.errorMessage = "Respuesta inválida al aplicar el fondo.";
        }
    }
}
