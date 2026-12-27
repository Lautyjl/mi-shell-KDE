//! Motor de tiling dinámico estilo Hyprland (layout Dwindle / espiral binaria) para KWin 6.
//!
//! Genera y gestiona el script `mi-shell-kde-tiling` en `$XDG_RUNTIME_DIR/mi-shell-kde-tiling.js`,
//! manteniendo en memoria la lista de ventanas flotantes de la sesión (`floating_window_ids`) y el
//! orden preferido para intercambiar con la ventana maestra (`swap_master`).

use std::collections::{HashMap, HashSet};
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

use serde_json::{Value, json};

pub const TILING_SCRIPT_NAME: &str = "mi-shell-kde-tiling";
const TILING_SCRIPT_FILENAME: &str = "mi-shell-kde-tiling.js";

pub const DEFAULT_INNER_GAP: i32 = 10;
pub const DEFAULT_OUTER_GAP: i32 = 10;
pub const DEFAULT_MASTER_RATIO: f64 = 0.52;

pub const MIN_GAP: i32 = 0;
pub const MAX_GAP: i32 = 32;
pub const MIN_MASTER_RATIO: f64 = 0.35;
pub const MAX_MASTER_RATIO: f64 = 0.70;

pub const DEFAULT_EXCLUDED_CLASSES: &[&str] = &[
    "quickshell",
    "kdialog",
    "spectacle",
    "org.kde.polkit-kde-authentication-agent-1",
    "steam",
    "xwaylandvideobridge",
    "pollymc",
    "minecraft",
    "gamescope",
];

#[derive(Debug, Clone)]
pub struct TilingParams {
    pub enabled: bool,
    pub inner_gap: i32,
    pub outer_gap: i32,
    pub master_ratio: f64,
    pub excluded_classes: Vec<String>,
}

impl Default for TilingParams {
    fn default() -> Self {
        Self {
            enabled: false,
            inner_gap: DEFAULT_INNER_GAP,
            outer_gap: DEFAULT_OUTER_GAP,
            master_ratio: DEFAULT_MASTER_RATIO,
            excluded_classes: DEFAULT_EXCLUDED_CLASSES
                .iter()
                .map(|s| s.to_string())
                .collect(),
        }
    }
}

pub fn sanitize_gap(value: i32, default_value: i32) -> i32 {
    if value < MIN_GAP || value > MAX_GAP {
        return value.clamp(MIN_GAP, MAX_GAP);
    }
    let _ = default_value;
    value
}

pub fn sanitize_master_ratio(value: f64) -> f64 {
    if !value.is_finite() {
        return DEFAULT_MASTER_RATIO;
    }
    let clamped = value.clamp(MIN_MASTER_RATIO, MAX_MASTER_RATIO);
    (clamped * 100.0).round() / 100.0
}

pub fn sanitize_excluded_classes(raw: &[String]) -> Vec<String> {
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    for entry in raw {
        let norm = entry.trim().to_lowercase();
        if norm.is_empty() || norm.len() > 128 {
            continue;
        }
        if seen.insert(norm.clone()) {
            out.push(norm);
        }
    }
    out
}

#[derive(Debug, Clone)]
pub struct TilingState {
    pub enabled: bool,
    pub inner_gap: i32,
    pub outer_gap: i32,
    pub master_ratio: f64,
    pub excluded_classes: Vec<String>,
    pub floating_window_ids: HashSet<String>,
    pub preferred_order: Vec<String>,
}

impl Default for TilingState {
    fn default() -> Self {
        let defaults = TilingParams::default();
        Self {
            enabled: defaults.enabled,
            inner_gap: defaults.inner_gap,
            outer_gap: defaults.outer_gap,
            master_ratio: defaults.master_ratio,
            excluded_classes: defaults.excluded_classes,
            floating_window_ids: HashSet::new(),
            preferred_order: Vec::new(),
        }
    }
}

impl TilingState {
    pub fn apply_sync(
        &mut self,
        enabled: Option<bool>,
        inner_gap: Option<i32>,
        outer_gap: Option<i32>,
        master_ratio: Option<f64>,
        excluded_classes: Option<Vec<String>>,
    ) {
        if let Some(en) = enabled {
            self.enabled = en;
        }
        if let Some(gap) = inner_gap {
            self.inner_gap = sanitize_gap(gap, DEFAULT_INNER_GAP);
        }
        if let Some(gap) = outer_gap {
            self.outer_gap = sanitize_gap(gap, DEFAULT_OUTER_GAP);
        }
        if let Some(ratio) = master_ratio {
            self.master_ratio = sanitize_master_ratio(ratio);
        }
        if let Some(list) = excluded_classes {
            self.excluded_classes = sanitize_excluded_classes(&list);
        }
    }

    /// Agrega o quita un `internalId` de `floating_window_ids`.
    /// Devuelve `true` si la ventana quedó flotante, `false` si volvió al tiling.
    pub fn toggle_floating(&mut self, win_id: &str) -> bool {
        let id = win_id.trim();
        if id.is_empty() {
            return false;
        }
        if self.floating_window_ids.contains(id) {
            self.floating_window_ids.remove(id);
            false
        } else {
            self.floating_window_ids.insert(id.to_string());
            true
        }
    }

    /// Intercambia la ventana activa con la ventana maestra (índice 0) en el escritorio actual.
    /// Si la ventana activa ya es la maestra y hay 2+ ventanas, la intercambia con la segunda.
    pub fn swap_master(&mut self, active_id: &str, desktop_ids: &[String]) -> bool {
        let active = active_id.trim();
        if active.is_empty() || desktop_ids.len() < 2 {
            return false;
        }

        // Deduplica los IDs del escritorio preservando el orden recibido de KWin.
        let mut seen = HashSet::new();
        let mut unique_ids = Vec::with_capacity(desktop_ids.len());
        for raw in desktop_ids {
            let id = raw.trim();
            if !id.is_empty() && seen.insert(id.to_string()) {
                unique_ids.push(id.to_string());
            }
        }
        if unique_ids.len() < 2 {
            return false;
        }

        // Asegura que todos los IDs actuales existan en `preferred_order`.
        for id in &unique_ids {
            if !self.preferred_order.iter().any(|existing| existing == id) {
                self.preferred_order.push(id.clone());
            }
        }

        // Orden efectivo del escritorio actual según `preferred_order`.
        let desktop_set: HashSet<&str> = unique_ids.iter().map(|s| s.as_str()).collect();
        let mut desktop_slots: Vec<usize> = Vec::with_capacity(unique_ids.len());
        let mut desktop_order: Vec<String> = Vec::with_capacity(unique_ids.len());
        for (idx, id) in self.preferred_order.iter().enumerate() {
            if desktop_set.contains(id.as_str()) {
                desktop_slots.push(idx);
                desktop_order.push(id.clone());
            }
        }

        let Some(active_pos) = desktop_order.iter().position(|id| id == active) else {
            return false;
        };
        let target_pos = if active_pos == 0 { 1 } else { 0 };
        desktop_order.swap(active_pos, target_pos);

        for (slot_idx, new_id) in desktop_slots.into_iter().zip(desktop_order.into_iter()) {
            self.preferred_order[slot_idx] = new_id;
        }
        true
    }

    pub fn status_json(&self) -> Value {
        let mut floating: Vec<&String> = self.floating_window_ids.iter().collect();
        floating.sort();
        json!({
            "type": "tiling",
            "enabled": self.enabled,
            "innerGap": self.inner_gap,
            "outerGap": self.outer_gap,
            "masterRatio": self.master_ratio,
            "floatingCount": self.floating_window_ids.len(),
            "floatingWindowIds": floating,
        })
    }

    pub fn build_dwindle_js(&self) -> String {
        let excluded_map: HashMap<&str, bool> = self
            .excluded_classes
            .iter()
            .map(|c| (c.as_str(), true))
            .collect();
        let floating_map: HashMap<&str, bool> = self
            .floating_window_ids
            .iter()
            .map(|id| (id.as_str(), true))
            .collect();
        let order_map: HashMap<&str, usize> = self
            .preferred_order
            .iter()
            .enumerate()
            .map(|(idx, id)| (id.as_str(), idx))
            .collect();

        let excluded_json =
            serde_json::to_string(&excluded_map).unwrap_or_else(|_| "{}".to_string());
        let floating_json =
            serde_json::to_string(&floating_map).unwrap_or_else(|_| "{}".to_string());
        let order_json = serde_json::to_string(&order_map).unwrap_or_else(|_| "{}".to_string());

        let inner_gap = self.inner_gap;
        let outer_gap = self.outer_gap;
        let master_ratio = self.master_ratio;

        format!(
            r#"(function () {{
    const INNER_GAP = {inner_gap};
    const OUTER_GAP = {outer_gap};
    const MASTER_RATIO = {master_ratio:.4};
    const EXCLUDED_CLASSES = {excluded_json};
    const FLOATING_IDS = {floating_json};
    const PREFERRED_ORDER = {order_json};
    const MAXIMIZE_AREA = (typeof KWin !== "undefined" && KWin.MaximizeArea !== undefined) ? KWin.MaximizeArea : 2;

    const connected = ({{}});
    let isTiling = false;

    function hasOwn(obj, key) {{
        return Object.prototype.hasOwnProperty.call(obj, key);
    }}

    function isTileable(w) {{
        if (!w)
            return false;
        if (!w.normalWindow || w.minimized || w.fullScreen || w.skipTaskbar || w.popupWindow || w.transient)
            return false;
        if (!w.moveable || !w.resizeable)
            return false;
        const id = String(w.internalId || "");
        if (!id || hasOwn(FLOATING_IDS, id))
            return false;
        const rc = String(w.resourceClass || "").trim().toLowerCase();
        const rn = String(w.resourceName || "").trim().toLowerCase();
        if ((rc && hasOwn(EXCLUDED_CLASSES, rc)) || (rn && hasOwn(EXCLUDED_CLASSES, rn)))
            return false;
        return true;
    }}

    function isOnDesktop(w, desktop) {{
        if (w.onAllDesktops)
            return true;
        const desktops = w.desktops;
        if (!desktops || desktops.length === 0)
            return true;
        for (let i = 0; i < desktops.length; i++) {{
            const d = desktops[i];
            if (d === desktop || (d && desktop && d.id && desktop.id && d.id === desktop.id))
                return true;
        }}
        return false;
    }}

    function isAnyWindowResizing(list) {{
        for (let i = 0; i < list.length; i++) {{
            const w = list[i];
            if (w && (w.move || w.resize))
                return true;
        }}
        return false;
    }}

    function applyGeometry(w, rect) {{
        if (!w || w.move || w.resize || w.fullScreen || w.minimized)
            return;
        const nx = Math.round(rect.x);
        const ny = Math.round(rect.y);
        const nw = Math.round(rect.width);
        const nh = Math.round(rect.height);
        if (nw <= 0 || nh <= 0)
            return;
        if (w.tile)
            w.tile = null;
        if (w.maximizeMode && w.maximizeMode !== 0 && typeof w.setMaximize === "function")
            w.setMaximize(false, false);
        const cur = w.frameGeometry;
        if (cur &&
            Math.abs(cur.x - nx) <= 1 &&
            Math.abs(cur.y - ny) <= 1 &&
            Math.abs(cur.width - nw) <= 1 &&
            Math.abs(cur.height - nh) <= 1) {{
            return;
        }}
        w.frameGeometry = {{ x: nx, y: ny, width: nw, height: nh }};
    }}

    function dwindle(wins, startIdx, rect, depth) {{
        const remaining = wins.length - startIdx;
        if (remaining <= 0)
            return;
        if (rect.width <= 0 || rect.height <= 0)
            return;
        if (remaining === 1) {{
            applyGeometry(wins[startIdx], rect);
            return;
        }}
        const ratio = depth === 0 ? MASTER_RATIO : 0.5;
        if (rect.width >= rect.height) {{
            const availW = Math.max(0, rect.width - INNER_GAP);
            const w1 = Math.round(availW * ratio);
            const w2 = availW - w1;
            applyGeometry(wins[startIdx], {{
                x: rect.x,
                y: rect.y,
                width: w1,
                height: rect.height
            }});
            dwindle(wins, startIdx + 1, {{
                x: rect.x + w1 + INNER_GAP,
                y: rect.y,
                width: w2,
                height: rect.height
            }}, depth + 1);
        }} else {{
            const availH = Math.max(0, rect.height - INNER_GAP);
            const h1 = Math.round(availH * ratio);
            const h2 = availH - h1;
            applyGeometry(wins[startIdx], {{
                x: rect.x,
                y: rect.y,
                width: rect.width,
                height: h1
            }});
            dwindle(wins, startIdx + 1, {{
                x: rect.x,
                y: rect.y + h1 + INNER_GAP,
                width: rect.width,
                height: h2
            }}, depth + 1);
        }}
    }}

    function tileAll(excludeId) {{
        if (isTiling)
            return;
        const list = workspace.windowList();
        if (!list || list.length === 0)
            return;
        if (isAnyWindowResizing(list))
            return;
        const curDesktop = workspace.currentDesktop;
        if (!curDesktop)
            return;

        isTiling = true;
        try {{
            const groups = ({{}});
            const groupKeys = [];
            for (let i = 0; i < list.length; i++) {{
                const w = list[i];
                if (!w)
                    continue;
                const id = String(w.internalId || "");
                if (excludeId && id === excludeId)
                    continue;
                if (!isTileable(w))
                    continue;
                if (!isOnDesktop(w, curDesktop))
                    continue;
                const output = w.output;
                const outKey = (output && output.name) ? String(output.name) : "default";
                if (!hasOwn(groups, outKey)) {{
                    groups[outKey] = {{ output: output, wins: [] }};
                    groupKeys.push(outKey);
                }}
                groups[outKey].wins.push(w);
            }}

            for (let g = 0; g < groupKeys.length; g++) {{
                const group = groups[groupKeys[g]];
                const wins = group.wins;
                if (wins.length === 0)
                    continue;
                wins.sort(function (a, b) {{
                    const ia = String(a.internalId || "");
                    const ib = String(b.internalId || "");
                    const oa = hasOwn(PREFERRED_ORDER, ia) ? PREFERRED_ORDER[ia] : 1000000;
                    const ob = hasOwn(PREFERRED_ORDER, ib) ? PREFERRED_ORDER[ib] : 1000000;
                    if (oa !== ob)
                        return oa - ob;
                    return 0;
                }});
                const area = workspace.clientArea(MAXIMIZE_AREA, group.output, curDesktop);
                if (!area || area.width <= 0 || area.height <= 0)
                    continue;
                const usable = {{
                    x: Math.round(area.x + OUTER_GAP),
                    y: Math.round(area.y + OUTER_GAP),
                    width: Math.round(area.width - OUTER_GAP * 2),
                    height: Math.round(area.height - OUTER_GAP * 2)
                }};
                if (usable.width <= 0 || usable.height <= 0)
                    continue;
                dwindle(wins, 0, usable, 0);
            }}
        }} finally {{
            isTiling = false;
        }}
    }}

    function connectWindow(w) {{
        if (!w)
            return;
        const id = String(w.internalId || "");
        if (!id || connected[id])
            return;
        connected[id] = true;

        const signals = [
            "minimizedChanged",
            "fullScreenChanged",
            "desktopsChanged",
            "onAllDesktopsChanged",
            "outputChanged",
            "interactiveMoveResizeFinished",
            "skipTaskbarChanged",
            "resourceClassChanged"
        ];
        for (let i = 0; i < signals.length; i++) {{
            const sig = w[signals[i]];
            if (sig && typeof sig.connect === "function") {{
                sig.connect(function () {{
                    tileAll("");
                }});
            }}
        }}
    }}

    function onWindowAdded(w) {{
        connectWindow(w);
        tileAll("");
    }}

    function onWindowRemoved(w) {{
        let removedId = "";
        if (w) {{
            removedId = String(w.internalId || "");
            if (removedId && connected[removedId])
                delete connected[removedId];
        }}
        tileAll(removedId);
    }}

    const existing = workspace.windowList();
    for (let i = 0; i < existing.length; i++)
        connectWindow(existing[i]);

    workspace.windowAdded.connect(onWindowAdded);
    workspace.windowRemoved.connect(onWindowRemoved);
    workspace.currentDesktopChanged.connect(function () {{
        tileAll("");
    }});

    tileAll("");
}})();
"#
        )
    }

    pub fn build_swap_master_js(&self) -> String {
        let excluded_map: HashMap<&str, bool> = self
            .excluded_classes
            .iter()
            .map(|c| (c.as_str(), true))
            .collect();
        let floating_map: HashMap<&str, bool> = self
            .floating_window_ids
            .iter()
            .map(|id| (id.as_str(), true))
            .collect();

        let excluded_json =
            serde_json::to_string(&excluded_map).unwrap_or_else(|_| "{}".to_string());
        let floating_json =
            serde_json::to_string(&floating_map).unwrap_or_else(|_| "{}".to_string());

        format!(
            r#"(function () {{
    const EXCLUDED_CLASSES = {excluded_json};
    const FLOATING_IDS = {floating_json};

    function hasOwn(obj, key) {{
        return Object.prototype.hasOwnProperty.call(obj, key);
    }}

    function isTileable(w) {{
        if (!w)
            return false;
        if (!w.normalWindow || w.minimized || w.fullScreen || w.skipTaskbar || w.popupWindow || w.transient)
            return false;
        if (!w.moveable || !w.resizeable)
            return false;
        const id = String(w.internalId || "");
        if (!id || hasOwn(FLOATING_IDS, id))
            return false;
        const rc = String(w.resourceClass || "").trim().toLowerCase();
        const rn = String(w.resourceName || "").trim().toLowerCase();
        if ((rc && hasOwn(EXCLUDED_CLASSES, rc)) || (rn && hasOwn(EXCLUDED_CLASSES, rn)))
            return false;
        return true;
    }}

    function isOnDesktop(w, desktop) {{
        if (w.onAllDesktops)
            return true;
        const desktops = w.desktops;
        if (!desktops || desktops.length === 0)
            return true;
        for (let i = 0; i < desktops.length; i++) {{
            const d = desktops[i];
            if (d === desktop || (d && desktop && d.id && desktop.id && d.id === desktop.id))
                return true;
        }}
        return false;
    }}

    const active = workspace.activeWindow;
    if (!active || !isTileable(active))
        return;
    const activeId = String(active.internalId || "");
    if (!activeId)
        return;

    const curDesktop = workspace.currentDesktop;
    if (!curDesktop)
        return;
    const activeOut = (active.output && active.output.name) ? String(active.output.name) : "default";

    const list = workspace.windowList();
    const ids = [];
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (!isTileable(w) || !isOnDesktop(w, curDesktop))
            continue;
        const outName = (w.output && w.output.name) ? String(w.output.name) : "default";
        if (outName !== activeOut)
            continue;
        const id = String(w.internalId || "");
        if (id)
            ids.push(id);
    }}
    if (ids.length < 2)
        return;

    callDBus(
        "org.kde.miShellKDE.Windows",
        "/Windows",
        "org.kde.miShellKDE.Windows",
        "tilingAction",
        "swap_master",
        JSON.stringify({{ active: activeId, ids: ids }})
    );
}})();
"#
        )
    }
}

pub fn build_toggle_float_active_js() -> String {
    r#"(function () {
    const w = workspace.activeWindow;
    if (!w || !w.normalWindow)
        return;
    const id = String(w.internalId || "");
    if (!id)
        return;
    callDBus(
        "org.kde.miShellKDE.Windows",
        "/Windows",
        "org.kde.miShellKDE.Windows",
        "tilingAction",
        "toggle_float",
        id
    );
})();
"#
    .to_string()
}

pub fn resolve_tiling_script_path(fallback_dir: &Path) -> PathBuf {
    if let Some(xdg) = std::env::var_os("XDG_RUNTIME_DIR")
        && !xdg.is_empty()
    {
        let dir = PathBuf::from(xdg);
        if dir.is_dir() {
            return dir.join(TILING_SCRIPT_FILENAME);
        }
    }
    fallback_dir.join(TILING_SCRIPT_FILENAME)
}

pub fn write_script_atomic(path: &Path, content: &str) -> io::Result<()> {
    let tmp_name = format!(
        ".{}.tmp-{}",
        path.file_name()
            .and_then(|n| n.to_str())
            .unwrap_or(TILING_SCRIPT_FILENAME),
        std::process::id()
    );
    let tmp_path = path.with_file_name(tmp_name);
    fs::write(&tmp_path, content)?;
    if let Err(err) = fs::rename(&tmp_path, path) {
        let _ = fs::remove_file(&tmp_path);
        return Err(err);
    }
    Ok(())
}

pub fn remove_script_file(path: &Path) {
    let _ = fs::remove_file(path);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sanitize_parameters_clamps_and_normalizes() {
        assert_eq!(sanitize_gap(-5, DEFAULT_INNER_GAP), 0);
        assert_eq!(sanitize_gap(12, DEFAULT_INNER_GAP), 12);
        assert_eq!(sanitize_gap(99, DEFAULT_INNER_GAP), 32);

        assert!((sanitize_master_ratio(0.10) - 0.35).abs() < 1e-6);
        assert!((sanitize_master_ratio(0.524) - 0.52).abs() < 1e-6);
        assert!((sanitize_master_ratio(0.95) - 0.70).abs() < 1e-6);
        assert!((sanitize_master_ratio(f64::NAN) - DEFAULT_MASTER_RATIO).abs() < 1e-6);

        let raw = vec![
            "  Steam  ".to_string(),
            "steam".to_string(),
            "".to_string(),
            "KDialog".to_string(),
        ];
        assert_eq!(
            sanitize_excluded_classes(&raw),
            vec!["steam".to_string(), "kdialog".to_string()]
        );
    }

    #[test]
    fn toggle_floating_adds_and_removes_window_ids() {
        let mut state = TilingState::default();
        assert!(state.floating_window_ids.is_empty());

        assert!(state.toggle_floating("{win-1}"));
        assert!(state.floating_window_ids.contains("{win-1}"));

        assert!(state.toggle_floating("  {win-2} "));
        assert_eq!(state.floating_window_ids.len(), 2);

        assert!(!state.toggle_floating("{win-1}"));
        assert!(!state.floating_window_ids.contains("{win-1}"));
        assert!(state.floating_window_ids.contains("{win-2}"));

        assert!(!state.toggle_floating("   "));
    }

    #[test]
    fn swap_master_swaps_active_with_master_and_handles_master_case() {
        let mut state = TilingState::default();
        let desktop = vec![
            "w1".to_string(),
            "w2".to_string(),
            "w3".to_string(),
        ];

        // Activa w3 -> intercambia con maestra w1
        assert!(state.swap_master("w3", &desktop));
        assert_eq!(state.preferred_order, vec!["w3", "w2", "w1"]);

        // Activa ya es maestra (w3) -> intercambia con segunda (w2)
        assert!(state.swap_master("w3", &desktop));
        assert_eq!(state.preferred_order, vec!["w2", "w3", "w1"]);

        // Con menos de 2 ventanas no cambia nada
        assert!(!state.swap_master("w2", &["w2".to_string()]));
    }

    #[test]
    fn swap_master_preserves_other_desktops_slots() {
        let mut state = TilingState::default();
        state.preferred_order = vec![
            "d1-a".to_string(),
            "d2-a".to_string(),
            "d1-b".to_string(),
            "d2-b".to_string(),
        ];
        let desktop2 = vec!["d2-a".to_string(), "d2-b".to_string()];
        assert!(state.swap_master("d2-b", &desktop2));
        assert_eq!(
            state.preferred_order,
            vec!["d1-a", "d2-b", "d1-b", "d2-a"]
        );
    }

    #[test]
    fn generated_dwindle_script_contains_guards_and_params() {
        let mut state = TilingState::default();
        state.apply_sync(
            Some(true),
            Some(14),
            Some(8),
            Some(0.6),
            Some(vec!["Steam".to_string(), "pollymc".to_string()]),
        );
        state.toggle_floating("{float-1}");

        let js = state.build_dwindle_js();
        assert!(js.contains("const INNER_GAP = 14;"));
        assert!(js.contains("const OUTER_GAP = 8;"));
        assert!(js.contains("const MASTER_RATIO = 0.6000;"));
        assert!(js.contains("\"steam\":true"));
        assert!(js.contains("\"pollymc\":true"));
        assert!(js.contains("\"{float-1}\":true"));
        assert!(js.contains("w.normalWindow"));
        assert!(js.contains("w.fullScreen"));
        assert!(js.contains("w.move || w.resize"));
        assert!(js.contains("let isTiling = false;"));
        assert!(js.contains("workspace.clientArea(MAXIMIZE_AREA"));
        assert!(js.contains("workspace.windowAdded.connect"));
        assert!(js.contains("workspace.windowRemoved.connect"));
        assert!(js.contains("workspace.currentDesktopChanged.connect"));
        assert!(js.contains("Math.round"));
    }

    #[test]
    fn generated_action_scripts_call_dbus_tiling_action() {
        let float_js = build_toggle_float_active_js();
        assert!(float_js.contains("\"tilingAction\""));
        assert!(float_js.contains("\"toggle_float\""));

        let state = TilingState::default();
        let swap_js = state.build_swap_master_js();
        assert!(swap_js.contains("\"tilingAction\""));
        assert!(swap_js.contains("\"swap_master\""));
    }
}
