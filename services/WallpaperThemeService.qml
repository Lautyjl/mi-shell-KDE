pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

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

    readonly property string appletsRcPath: root.configBase + "/plasma-org.kde.plasma.desktop-appletsrc"
    readonly property string cachePath: root.cacheBase + "/mi-shell-KDE/wallpaper-theme.json"
    readonly property string frameTempPath: "/tmp/mi-shell-kde-wallpaper-frame.png"

    readonly property var fallbackPalette: ({
        id: "dynamic",
        label: "Dinámica (Fondo)",
        background: "#121318",
        surface: "#181a21",
        surfaceElevated: "#20232c",
        surfaceHover: "#2a2e3a",
        surfaceActive: "#353a49",
        accent: "#8ab4f8",
        accentSoft: "#b3cefa",
        textPrimary: "#eceff4",
        textSecondary: "#c4cbd8",
        textMuted: "#8c95a6",
        danger: "#f28b82"
    })

    property bool hasPalette: false
    property bool analyzing: false
    property bool fromCache: false
    property string sourceType: ""
    property string sourcePath: ""
    property string sourceName: ""
    property string framePath: ""
    property string errorMessage: ""
    property string cacheKey: ""
    property var palette: root.fallbackPalette
    property bool _pendingForce: false
    property bool _pendingRefresh: false

    readonly property string accentHex: String(root.palette.accent || root.fallbackPalette.accent)
    readonly property string accentSoftHex: String(root.palette.accentSoft || root.fallbackPalette.accentSoft)
    readonly property string backgroundHex: String(root.palette.background || root.fallbackPalette.background)
    readonly property string surfaceHex: String(root.palette.surface || root.fallbackPalette.surface)
    readonly property string surfaceElevatedHex: String(root.palette.surfaceElevated || root.fallbackPalette.surfaceElevated)
    readonly property string textPrimaryHex: String(root.palette.textPrimary || root.fallbackPalette.textPrimary)

    readonly property string sourceTypeLabel: {
        if (root.sourceType === "video")
            return "Video";
        if (root.sourceType === "image")
            return "Imagen";
        return "Sin detectar";
    }

    // Script Python liviano (0% CPU en reposo; solo se invoca con debounce de 400 ms al cambiar el fondo o al reanalizar)
    readonly property string _analyzerScript: [
        "import colorsys, json, math, os, re, subprocess, sys, tempfile, urllib.parse",
        "from PIL import Image",
        "",
        "appletsrc = sys.argv[1]",
        "cache_path = sys.argv[2]",
        "frame_path = sys.argv[3]",
        "force = sys.argv[4] == '1'",
        "",
        "def emit(obj):",
        "    print(json.dumps(obj, ensure_ascii=False))",
        "",
        "def parse_ini(path):",
        "    sections = {}",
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
        "def decode_uri(raw):",
        "    s = (raw or '').strip()",
        "    if not s:",
        "        return ''",
        "    if s.startswith('file://'):",
        "        parsed = urllib.parse.urlparse(s)",
        "        return urllib.parse.unquote(parsed.path)",
        "    return s",
        "",
        "def resolve_image_path(path):",
        "    if not path:",
        "        return ''",
        "    if os.path.isfile(path):",
        "        return path",
        "    if os.path.isdir(path):",
        "        exts = ('.png', '.jpg', '.jpeg', '.webp', '.bmp')",
        "        candidates = [",
        "            os.path.join(path, 'contents', 'images_dark'),",
        "            os.path.join(path, 'contents', 'images'),",
        "            path,",
        "        ]",
        "        for folder in candidates:",
        "            if not os.path.isdir(folder):",
        "                continue",
        "            files = []",
        "            for name in os.listdir(folder):",
        "                full = os.path.join(folder, name)",
        "                if os.path.isfile(full) and name.lower().endswith(exts):",
        "                    try:",
        "                        files.append((os.path.getsize(full), full))",
        "                    except OSError:",
        "                        pass",
        "            if files:",
        "                files.sort(reverse=True)",
        "                return files[0][1]",
        "    return ''",
        "",
        "def find_active_wallpaper(sections):",
        "    containments = []",
        "    for sec, data in sections.items():",
        "        m = re.match(r'^Containments\\]\\[(\\d+)$', sec)",
        "        if not m:",
        "            continue",
        "        wp_plugin = data.get('wallpaperplugin', '').strip()",
        "        if not wp_plugin:",
        "            continue",
        "        plugin = data.get('plugin', '').strip()",
        "        last_screen = data.get('lastScreen', '').strip()",
        "        priority = 0 if last_screen == '0' else (1 if plugin in ('org.kde.plasma.folder', 'org.kde.desktopcontainment') else 2)",
        "        containments.append((priority, int(m.group(1)), m.group(1), wp_plugin))",
        "    containments.sort()",
        "    for _, _, cid, wp_plugin in containments:",
        "        if wp_plugin == 'luisbocanegra.smart.video.wallpaper.reborn':",
        "            sec_name = f'Containments][{cid}][Wallpaper][{wp_plugin}][General'",
        "            gen = sections.get(sec_name, {})",
        "            video_path = ''",
        "            raw_urls = gen.get('VideoUrls', '')",
        "            if raw_urls:",
        "                try:",
        "                    arr = json.loads(raw_urls)",
        "                    if isinstance(arr, list):",
        "                        for item in arr:",
        "                            if isinstance(item, dict) and item.get('enabled', True) is not False:",
        "                                fn = decode_uri(str(item.get('filename', '')))",
        "                                if fn and os.path.isfile(fn):",
        "                                    video_path = fn",
        "                                    break",
        "                except Exception:",
        "                    pass",
        "            if not video_path:",
        "                last_v = decode_uri(gen.get('LastVideo', ''))",
        "                if last_v and os.path.isfile(last_v):",
        "                    video_path = last_v",
        "            if video_path:",
        "                return ('video', video_path)",
        "        elif wp_plugin in ('org.kde.image', 'org.kde.slideshow'):",
        "            sec_name = f'Containments][{cid}][Wallpaper][{wp_plugin}][General'",
        "            gen = sections.get(sec_name, {})",
        "            img = resolve_image_path(decode_uri(gen.get('Image', '')))",
        "            if not img and wp_plugin == 'org.kde.slideshow':",
        "                for sp in gen.get('SlidePaths', '').split(','):",
        "                    img = resolve_image_path(decode_uri(sp))",
        "                    if img:",
        "                        break",
        "            if img:",
        "                return ('image', img)",
        "    return ('', '')",
        "",
        "def extract_video_frame(video_path, out_path):",
        "    for ts in ('2', '0'):",
        "        try:",
        "            if os.path.exists(out_path):",
        "                os.remove(out_path)",
        "        except OSError:",
        "            pass",
        "        proc = subprocess.run(",
        "            ['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error', '-ss', ts, '-i', video_path, '-frames:v', '1', '-vf', 'scale=160:-1', out_path],",
        "            stdout=subprocess.DEVNULL,",
        "            stderr=subprocess.PIPE,",
        "            timeout=15",
        "        )",
        "        if proc.returncode == 0 and os.path.isfile(out_path) and os.path.getsize(out_path) > 0:",
        "            return True",
        "    return False",
        "",
        "def clamp(x, lo, hi):",
        "    return max(lo, min(hi, x))",
        "",
        "def hsl_to_rgb255(h, s, l):",
        "    r, g, b = colorsys.hls_to_rgb(h % 1.0, clamp(l, 0.0, 1.0), clamp(s, 0.0, 1.0))",
        "    return (int(round(r * 255)), int(round(g * 255)), int(round(b * 255)))",
        "",
        "def to_hex(rgb):",
        "    return '#%02x%02x%02x' % (clamp(rgb[0], 0, 255), clamp(rgb[1], 0, 255), clamp(rgb[2], 0, 255))",
        "",
        "def rel_lum(rgb):",
        "    def ch(c):",
        "        v = c / 255.0",
        "        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4",
        "    return 0.2126 * ch(rgb[0]) + 0.7152 * ch(rgb[1]) + 0.0722 * ch(rgb[2])",
        "",
        "def contrast(c1, c2):",
        "    l1, l2 = rel_lum(c1), rel_lum(c2)",
        "    hi, lo = max(l1, l2), min(l1, l2)",
        "    return (hi + 0.05) / (lo + 0.05)",
        "",
        "def ensure_contrast(h, s, l, bg_rgb, min_ratio):",
        "    cur_l = l",
        "    rgb = hsl_to_rgb255(h, s, cur_l)",
        "    while contrast(rgb, bg_rgb) < min_ratio and cur_l < 0.96:",
        "        cur_l = min(0.96, cur_l + 0.02)",
        "        rgb = hsl_to_rgb255(h, s, cur_l)",
        "    return rgb, cur_l",
        "",
        "def hue_dist_deg(a, b):",
        "    d = abs(a - b) % 360.0",
        "    return min(d, 360.0 - d)",
        "",
        "def build_palette(img_path):",
        "    with Image.open(img_path) as im:",
        "        im = im.convert('RGB')",
        "        im.thumbnail((160, 160))",
        "        pixels = list(im.get_flattened_data() if hasattr(im, 'get_flattened_data') else im.getdata())",
        "",
        "    def pick_hue(min_s, min_v, max_v):",
        "        bins = [0.0] * 36",
        "        bin_sin = [0.0] * 36",
        "        bin_cos = [0.0] * 36",
        "        bin_sat = [0.0] * 36",
        "        total = 0.0",
        "        for r, g, b in pixels:",
        "            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)",
        "            if v < min_v or (v > max_v and s < 0.15) or s < min_s:",
        "                continue",
        "            w = (s ** 1.35) * (0.35 + 0.65 * v)",
        "            idx = int(h * 36) % 36",
        "            ang = h * 2.0 * math.pi",
        "            bins[idx] += w",
        "            bin_sin[idx] += math.sin(ang) * w",
        "            bin_cos[idx] += math.cos(ang) * w",
        "            bin_sat[idx] += s * w",
        "            total += w",
        "        if total <= 0.0:",
        "            return None",
        "        best = max(range(36), key=lambda i: bins[i])",
        "        # Sumar bins vecinos para estabilidad circular de matiz",
        "        w_sum = 0.0",
        "        sx = 0.0",
        "        cx = 0.0",
        "        sat_sum = 0.0",
        "        for d in (-1, 0, 1):",
        "            i = (best + d) % 36",
        "            w_sum += bins[i]",
        "            sx += bin_sin[i]",
        "            cx += bin_cos[i]",
        "            sat_sum += bin_sat[i]",
        "        dom_h = (math.atan2(sx, cx) / (2.0 * math.pi)) % 1.0",
        "        avg_s = sat_sum / max(w_sum, 1e-6)",
        "        return (dom_h, avg_s)",
        "",
        "    picked = pick_hue(0.20, 0.14, 0.96)",
        "    if picked is None:",
        "        picked = pick_hue(0.08, 0.10, 0.98)",
        "    if picked is None:",
        "        dom_h, avg_s = 215.0 / 360.0, 0.18",
        "    else:",
        "        dom_h, avg_s = picked",
        "",
        "    bg_s = clamp(avg_s * 0.24, 0.07, 0.18)",
        "    surf_s = clamp(avg_s * 0.24, 0.07, 0.18)",
        "    card_s = clamp(avg_s * 0.22, 0.07, 0.17)",
        "    bg_rgb = hsl_to_rgb255(dom_h, bg_s, 0.065)",
        "    surf_rgb = hsl_to_rgb255(dom_h, surf_s, 0.095)",
        "    elev_rgb = hsl_to_rgb255(dom_h, card_s, 0.130)",
        "    hover_rgb = hsl_to_rgb255(dom_h, clamp(avg_s * 0.20, 0.06, 0.16), 0.175)",
        "    active_rgb = hsl_to_rgb255(dom_h, clamp(avg_s * 0.20, 0.06, 0.16), 0.225)",
        "",
        "    accent_s = clamp(max(avg_s, 0.54), 0.45, 0.78)",
        "    accent_rgb, accent_l = ensure_contrast(dom_h, accent_s, 0.64, elev_rgb, 4.5)",
        "    soft_rgb, _ = ensure_contrast(dom_h, clamp(accent_s * 0.58, 0.28, 0.50), max(0.76, accent_l + 0.10), elev_rgb, 6.0)",
        "",
        "    txt_pri_rgb, _ = ensure_contrast(dom_h, 0.10, 0.94, elev_rgb, 10.0)",
        "    txt_sec_rgb, _ = ensure_contrast(dom_h, 0.08, 0.77, elev_rgb, 5.2)",
        "    txt_mut_rgb, _ = ensure_contrast(dom_h, 0.07, 0.60, elev_rgb, 3.5)",
        "",
        "    # Si el acento ya es rojo cercano a 352°, desplazar danger a coral-ámbar para mantener claridad semántica",
        "    dom_deg = dom_h * 360.0",
        "    danger_deg = 22.0 if hue_dist_deg(dom_deg, 352.0) < 28.0 else 352.0",
        "    danger_rgb, _ = ensure_contrast(danger_deg / 360.0, 0.78, 0.65, elev_rgb, 4.5)",
        "",
        "    return {",
        "        'background': to_hex(bg_rgb),",
        "        'surface': to_hex(surf_rgb),",
        "        'surfaceElevated': to_hex(elev_rgb),",
        "        'surfaceHover': to_hex(hover_rgb),",
        "        'surfaceActive': to_hex(active_rgb),",
        "        'accent': to_hex(accent_rgb),",
        "        'accentSoft': to_hex(soft_rgb),",
        "        'textPrimary': to_hex(txt_pri_rgb),",
        "        'textSecondary': to_hex(txt_sec_rgb),",
        "        'textMuted': to_hex(txt_mut_rgb),",
        "        'danger': to_hex(danger_rgb),",
        "    }",
        "",
        "if not os.path.isfile(appletsrc):",
        "    emit({'ok': False, 'error': 'No se encontró plasma-org.kde.plasma.desktop-appletsrc'})",
        "    sys.exit(0)",
        "",
        "sections = parse_ini(appletsrc)",
        "source_type, source_path = find_active_wallpaper(sections)",
        "if not source_type or not source_path:",
        "    emit({'ok': False, 'error': 'No se detectó un fondo activo en Plasma'})",
        "    sys.exit(0)",
        "",
        "try:",
        "    st = os.stat(source_path)",
        "    cache_key = f'{source_type}|{source_path}|{st.st_mtime_ns}|{st.st_size}'",
        "except OSError as exc:",
        "    emit({'ok': False, 'error': f'No se pudo acceder al fondo: {exc}'})",
        "    sys.exit(0)",
        "",
        "if not force and os.path.isfile(cache_path):",
        "    try:",
        "        with open(cache_path, 'r', encoding='utf-8') as f:",
        "            cached = json.load(f)",
        "        if cached.get('cacheKey') == cache_key and isinstance(cached.get('palette'), dict):",
        "            cached['ok'] = True",
        "            cached['cached'] = True",
        "            emit(cached)",
        "            sys.exit(0)",
        "    except Exception:",
        "        pass",
        "",
        "analyze_target = source_path",
        "frame_out = ''",
        "if source_type == 'video':",
        "    if not extract_video_frame(source_path, frame_path):",
        "        emit({'ok': False, 'error': 'ffmpeg no pudo extraer un fotograma del video activo', 'sourceType': source_type, 'sourcePath': source_path})",
        "        sys.exit(0)",
        "    analyze_target = frame_path",
        "    frame_out = frame_path",
        "",
        "try:",
        "    palette = build_palette(analyze_target)",
        "except Exception as exc:",
        "    emit({'ok': False, 'error': f'Error al analizar imagen: {exc}', 'sourceType': source_type, 'sourcePath': source_path})",
        "    sys.exit(0)",
        "",
        "result = {",
        "    'ok': True,",
        "    'cached': False,",
        "    'cacheKey': cache_key,",
        "    'sourceType': source_type,",
        "    'sourcePath': source_path,",
        "    'sourceName': os.path.basename(source_path),",
        "    'framePath': frame_out,",
        "    'palette': palette,",
        "}",
        "try:",
        "    d = os.path.dirname(cache_path)",
        "    os.makedirs(d, exist_ok=True)",
        "    fd, tmp = tempfile.mkstemp(prefix='.wallpaper-theme-', dir=d)",
        "    os.write(fd, (json.dumps(result, ensure_ascii=False, indent=2) + '\\n').encode('utf-8'))",
        "    os.close(fd)",
        "    os.replace(tmp, cache_path)",
        "except OSError:",
        "    pass",
        "",
        "emit(result)"
    ].join("\n")

    FileView {
        id: appletsRcFile
        path: root.appletsRcPath
        preload: true
        printErrors: false
        watchChanges: true

        onLoaded: debounceTimer.restart()
        onFileChanged: {
            debounceTimer.restart();
            appletsRcFile.reload();
        }
        onLoadFailed: {
            root.errorMessage = "No se encontró plasma-org.kde.plasma.desktop-appletsrc";
        }
    }

    Timer {
        id: debounceTimer
        interval: 400
        repeat: false
        onTriggered: root.refresh(false)
    }

    Process {
        id: analyzeProcess
        stdout: StdioCollector {
            onStreamFinished: root._handleResult(this.text)
        }
        onExited: function() {
            root.analyzing = false;
            if (root._pendingRefresh) {
                const forceNext = root._pendingForce;
                root._pendingRefresh = false;
                root._pendingForce = false;
                root.refresh(forceNext);
            }
        }
    }

    Component.onCompleted: debounceTimer.restart()

    function refresh(force) {
        const useForce = Boolean(force);
        if (analyzeProcess.running) {
            root._pendingRefresh = true;
            root._pendingForce = root._pendingForce || useForce;
            return;
        }
        root.analyzing = true;
        analyzeProcess.command = [
            "python3",
            "-c",
            root._analyzerScript,
            root.appletsRcPath,
            root.cachePath,
            root.frameTempPath,
            useForce ? "1" : "0"
        ];
        analyzeProcess.running = true;
    }

    function _handleResult(rawText) {
        const text = String(rawText || "").trim();
        if (text.length === 0) {
            root.errorMessage = "Sin respuesta al analizar el fondo";
            return;
        }
        try {
            const data = JSON.parse(text);
            if (!data || !data.ok || !data.palette) {
                root.errorMessage = String((data && data.error) || "No se pudo extraer la paleta del fondo");
                if (data && data.sourceType)
                    root.sourceType = String(data.sourceType);
                if (data && data.sourcePath)
                    root.sourcePath = String(data.sourcePath);
                return;
            }
            const p = data.palette;
            root.sourceType = String(data.sourceType || "");
            root.sourcePath = String(data.sourcePath || "");
            root.sourceName = String(data.sourceName || "");
            root.framePath = String(data.framePath || "");
            root.cacheKey = String(data.cacheKey || "");
            root.fromCache = Boolean(data.cached);
            root.errorMessage = "";
            root.palette = {
                id: "dynamic",
                label: "Dinámica (Fondo)",
                background: String(p.background || root.fallbackPalette.background),
                surface: String(p.surface || root.fallbackPalette.surface),
                surfaceElevated: String(p.surfaceElevated || root.fallbackPalette.surfaceElevated),
                surfaceHover: String(p.surfaceHover || root.fallbackPalette.surfaceHover),
                surfaceActive: String(p.surfaceActive || root.fallbackPalette.surfaceActive),
                accent: String(p.accent || root.fallbackPalette.accent),
                accentSoft: String(p.accentSoft || root.fallbackPalette.accentSoft),
                textPrimary: String(p.textPrimary || root.fallbackPalette.textPrimary),
                textSecondary: String(p.textSecondary || root.fallbackPalette.textSecondary),
                textMuted: String(p.textMuted || root.fallbackPalette.textMuted),
                danger: String(p.danger || root.fallbackPalette.danger)
            };
            root.hasPalette = true;
        } catch (err) {
            root.errorMessage = "Respuesta inválida del analizador de fondo";
        }
    }
}
