//! Recolección liviana de telemetría de hardware directo desde `/proc` y `/sys`.
//!
//! No ejecuta subprocesos externos (`sensors`, `top`, `python`) ni requiere crates adicionales.

use std::fs;
use std::path::{Path, PathBuf};

use serde_json::{Value, json};

#[derive(Default)]
struct GpuPaths {
    device_dir: PathBuf,
    busy_path: Option<PathBuf>,
    vram_used_path: Option<PathBuf>,
    vram_total_path: Option<PathBuf>,
    temp_edge_path: Option<PathBuf>,
    temp_junction_path: Option<PathBuf>,
    fan_rpm_path: Option<PathBuf>,
}

pub struct TelemetryCollector {
    prev_cpu: Option<(u64, u64)>,
    cpu_temp_path: Option<PathBuf>,
    cpu_temp_searched: bool,
    gpu: Option<GpuPaths>,
    gpu_searched: bool,
}

impl TelemetryCollector {
    pub fn new() -> Self {
        let mut collector = Self {
            prev_cpu: None,
            cpu_temp_path: None,
            cpu_temp_searched: false,
            gpu: None,
            gpu_searched: false,
        };
        // Captura línea base de /proc/stat para que la primera muestra emitida tenga delta real.
        collector.prev_cpu = read_cpu_times();
        collector
    }

    pub fn collect_json(&mut self) -> Value {
        let cpu_usage = self.sample_cpu_usage();
        let cpu_temp_c = self.sample_cpu_temp();
        let (ram_usage, ram_used_mb, ram_total_mb, ram_used_gb, ram_total_gb) = read_memory();

        if !self.gpu_searched {
            self.gpu = discover_gpu();
            self.gpu_searched = true;
        }

        let mut gpu_available = false;
        let mut gpu_usage: Option<u32> = None;
        let mut gpu_temp_edge_c: Option<f64> = None;
        let mut gpu_temp_junction_c: Option<f64> = None;
        let mut gpu_fan_rpm: Option<u32> = None;
        let mut vram_available = false;
        let mut vram_usage: u32 = 0;
        let mut vram_used_mb: f64 = 0.0;
        let mut vram_total_mb: f64 = 0.0;
        let mut vram_used_gb: f64 = 0.0;
        let mut vram_total_gb: f64 = 0.0;

        if let Some(gpu) = &self.gpu {
            if !gpu.device_dir.exists() {
                // Re-escanear en la próxima muestra si el dispositivo cambió (ej. reinicio de driver)
                self.gpu = None;
                self.gpu_searched = false;
            } else {
                if let Some(path) = &gpu.busy_path
                    && let Some(val) = read_u64(path)
                {
                    gpu_usage = Some(val.min(100) as u32);
                    gpu_available = true;
                }
                if let Some(path) = &gpu.temp_edge_path
                    && let Some(mc) = read_i64(path)
                    && mc > 0
                {
                    gpu_temp_edge_c = Some(round_1(mc as f64 / 1000.0));
                    gpu_available = true;
                }
                if let Some(path) = &gpu.temp_junction_path
                    && let Some(mc) = read_i64(path)
                    && mc > 0
                {
                    gpu_temp_junction_c = Some(round_1(mc as f64 / 1000.0));
                    gpu_available = true;
                }
                if let Some(path) = &gpu.fan_rpm_path
                    && let Some(rpm) = read_u64(path)
                {
                    gpu_fan_rpm = Some(rpm as u32);
                    gpu_available = true;
                }
                if let (Some(used_path), Some(total_path)) = (&gpu.vram_used_path, &gpu.vram_total_path)
                    && let (Some(used), Some(total)) = (read_u64(used_path), read_u64(total_path))
                    && total > 0
                {
                    let clamped_used = used.min(total);
                    vram_available = true;
                    gpu_available = true;
                    vram_used_mb = round_1(clamped_used as f64 / 1_048_576.0);
                    vram_total_mb = round_1(total as f64 / 1_048_576.0);
                    vram_used_gb = round_2(clamped_used as f64 / 1_073_741_824.0);
                    vram_total_gb = round_2(total as f64 / 1_073_741_824.0);
                    vram_usage = ((clamped_used as f64 / total as f64) * 100.0)
                        .round()
                        .clamp(0.0, 100.0) as u32;
                }
            }
        }

        json!({
            "type": "telemetry",
            "cpuUsage": cpu_usage,
            "cpuTempC": cpu_temp_c,
            "ramUsage": ram_usage,
            "ramUsedMb": ram_used_mb,
            "ramTotalMb": ram_total_mb,
            "ramUsedGb": ram_used_gb,
            "ramTotalGb": ram_total_gb,
            "gpuAvailable": gpu_available,
            "gpuUsage": gpu_usage,
            "gpuTempEdgeC": gpu_temp_edge_c,
            "gpuTempJunctionC": gpu_temp_junction_c,
            "gpuFanRpm": gpu_fan_rpm,
            "vramAvailable": vram_available,
            "vramUsage": vram_usage,
            "vramUsedMb": vram_used_mb,
            "vramTotalMb": vram_total_mb,
            "vramUsedGb": vram_used_gb,
            "vramTotalGb": vram_total_gb,
        })
    }

    fn sample_cpu_usage(&mut self) -> u32 {
        let Some((total, idle_all)) = read_cpu_times() else {
            return 0;
        };
        let mut usage = 0u32;
        if let Some((prev_total, prev_idle)) = self.prev_cpu
            && total > prev_total
        {
            let diff_total = total - prev_total;
            let diff_idle = idle_all.saturating_sub(prev_idle);
            let pct = (1.0 - (diff_idle as f64 / diff_total as f64)) * 100.0;
            usage = pct.round().clamp(0.0, 100.0) as u32;
        }
        self.prev_cpu = Some((total, idle_all));
        usage
    }

    fn sample_cpu_temp(&mut self) -> Option<f64> {
        if !self.cpu_temp_searched {
            self.cpu_temp_path = discover_cpu_temp_path();
            self.cpu_temp_searched = true;
        }
        if let Some(path) = &self.cpu_temp_path {
            if let Some(mc) = read_i64(path)
                && mc > 0
            {
                return Some(round_1(mc as f64 / 1000.0));
            }
            // Si falló la lectura de la ruta cacheada, re-descubrir en el próximo ciclo.
            self.cpu_temp_path = None;
            self.cpu_temp_searched = false;
        }
        None
    }
}

fn round_1(val: f64) -> f64 {
    (val * 10.0).round() / 10.0
}

fn round_2(val: f64) -> f64 {
    (val * 100.0).round() / 100.0
}

fn read_trimmed(path: &Path) -> Option<String> {
    fs::read_to_string(path).ok().map(|s| s.trim().to_string())
}

fn read_u64(path: &Path) -> Option<u64> {
    read_trimmed(path)?.parse::<u64>().ok()
}

fn read_i64(path: &Path) -> Option<i64> {
    read_trimmed(path)?.parse::<i64>().ok()
}

fn read_cpu_times() -> Option<(u64, u64)> {
    let text = fs::read_to_string("/proc/stat").ok()?;
    let line = text.lines().next()?;
    let mut parts = line.split_whitespace();
    if parts.next()? != "cpu" {
        return None;
    }
    let user = parts.next()?.parse::<u64>().ok()?;
    let nice = parts.next()?.parse::<u64>().ok()?;
    let sys = parts.next()?.parse::<u64>().ok()?;
    let idle = parts.next()?.parse::<u64>().ok()?;
    let iowait = parts.next().and_then(|s| s.parse::<u64>().ok()).unwrap_or(0);
    let irq = parts.next().and_then(|s| s.parse::<u64>().ok()).unwrap_or(0);
    let softirq = parts.next().and_then(|s| s.parse::<u64>().ok()).unwrap_or(0);
    let steal = parts.next().and_then(|s| s.parse::<u64>().ok()).unwrap_or(0);

    let idle_all = idle + iowait;
    let total = user + nice + sys + idle_all + irq + softirq + steal;
    Some((total, idle_all))
}

fn read_memory() -> (u32, f64, f64, f64, f64) {
    let Ok(text) = fs::read_to_string("/proc/meminfo") else {
        return (0, 0.0, 0.0, 0.0, 0.0);
    };
    let mut total_kb: u64 = 0;
    let mut available_kb: Option<u64> = None;
    let mut free_kb: u64 = 0;
    let mut buffers_kb: u64 = 0;
    let mut cached_kb: u64 = 0;

    for line in text.lines() {
        let Some((key, rest)) = line.split_once(':') else {
            continue;
        };
        let value = rest
            .split_whitespace()
            .next()
            .and_then(|s| s.parse::<u64>().ok());
        let Some(kb) = value else {
            continue;
        };
        match key {
            "MemTotal" => total_kb = kb,
            "MemAvailable" => available_kb = Some(kb),
            "MemFree" => free_kb = kb,
            "Buffers" => buffers_kb = kb,
            "Cached" => cached_kb = kb,
            _ => {}
        }
    }

    if total_kb == 0 {
        return (0, 0.0, 0.0, 0.0, 0.0);
    }

    let avail = available_kb.unwrap_or_else(|| free_kb.saturating_add(buffers_kb).saturating_add(cached_kb));
    let used_kb = total_kb.saturating_sub(avail);
    let usage = ((used_kb as f64 / total_kb as f64) * 100.0)
        .round()
        .clamp(0.0, 100.0) as u32;
    let used_mb = round_1(used_kb as f64 / 1024.0);
    let total_mb = round_1(total_kb as f64 / 1024.0);
    let used_gb = round_2(used_kb as f64 / 1_048_576.0);
    let total_gb = round_2(total_kb as f64 / 1_048_576.0);

    (usage, used_mb, total_mb, used_gb, total_gb)
}

fn hwmon_temp_inputs(dir: &Path) -> Vec<(u32, Option<String>, PathBuf)> {
    let Ok(entries) = fs::read_dir(dir) else {
        return Vec::new();
    };
    let mut found = Vec::new();
    for entry in entries.flatten() {
        let fname = entry.file_name();
        let Some(name) = fname.to_str() else {
            continue;
        };
        if let Some(rest) = name.strip_prefix("temp").and_then(|s| s.strip_suffix("_input"))
            && let Ok(idx) = rest.parse::<u32>()
        {
            let label = read_trimmed(&dir.join(format!("temp{idx}_label")));
            found.push((idx, label, entry.path()));
        }
    }
    found.sort_by_key(|(idx, _, _)| *idx);
    found
}

fn hwmon_fan_inputs(dir: &Path) -> Vec<(u32, PathBuf)> {
    let Ok(entries) = fs::read_dir(dir) else {
        return Vec::new();
    };
    let mut found = Vec::new();
    for entry in entries.flatten() {
        let fname = entry.file_name();
        let Some(name) = fname.to_str() else {
            continue;
        };
        if let Some(rest) = name.strip_prefix("fan").and_then(|s| s.strip_suffix("_input"))
            && let Ok(idx) = rest.parse::<u32>()
        {
            found.push((idx, entry.path()));
        }
    }
    found.sort_by_key(|(idx, _)| *idx);
    found
}

fn pick_labeled_temp(temps: &[(u32, Option<String>, PathBuf)], wanted: &[&str]) -> Option<PathBuf> {
    for target in wanted {
        for (_, label, path) in temps {
            if let Some(l) = label
                && l.eq_ignore_ascii_case(target)
                && read_i64(path).is_some_and(|v| v > 0)
            {
                return Some(path.clone());
            }
        }
    }
    None
}

fn pick_first_valid_temp(temps: &[(u32, Option<String>, PathBuf)]) -> Option<PathBuf> {
    for (_, _, path) in temps {
        if read_i64(path).is_some_and(|v| v > 0) {
            return Some(path.clone());
        }
    }
    None
}

fn discover_cpu_temp_path() -> Option<PathBuf> {
    let mut k10temp_dir: Option<PathBuf> = None;
    let mut coretemp_dir: Option<PathBuf> = None;
    let mut fallback_dir: Option<PathBuf> = None;

    if let Ok(entries) = fs::read_dir("/sys/class/hwmon") {
        let mut dirs: Vec<PathBuf> = entries.flatten().map(|e| e.path()).collect();
        dirs.sort();
        for dir in dirs {
            let Some(name) = read_trimmed(&dir.join("name")) else {
                continue;
            };
            match name.as_str() {
                "k10temp" if k10temp_dir.is_none() => k10temp_dir = Some(dir),
                "coretemp" if coretemp_dir.is_none() => coretemp_dir = Some(dir),
                "zenpower" | "cpu_thermal" | "acpitz" if fallback_dir.is_none() => {
                    fallback_dir = Some(dir);
                }
                _ => {}
            }
        }
    }

    // Prioridad AMD Ryzen: k10temp (Tdie / Tctl)
    if let Some(dir) = k10temp_dir {
        let temps = hwmon_temp_inputs(&dir);
        if let Some(path) = pick_labeled_temp(&temps, &["Tdie", "Tctl"])
            .or_else(|| pick_first_valid_temp(&temps))
        {
            return Some(path);
        }
    }

    // Fallback Intel: coretemp (Package id 0 / primer sensor)
    if let Some(dir) = coretemp_dir {
        let temps = hwmon_temp_inputs(&dir);
        if let Some(path) = pick_labeled_temp(&temps, &["Package id 0", "Core 0"])
            .or_else(|| pick_first_valid_temp(&temps))
        {
            return Some(path);
        }
    }

    // Otros hwmon de CPU conocidos
    if let Some(dir) = fallback_dir {
        let temps = hwmon_temp_inputs(&dir);
        if let Some(path) = pick_first_valid_temp(&temps) {
            return Some(path);
        }
    }

    // Último fallback: /sys/class/thermal/thermal_zone*
    if let Ok(entries) = fs::read_dir("/sys/class/thermal") {
        let mut zones: Vec<PathBuf> = entries
            .flatten()
            .filter_map(|e| {
                let name = e.file_name();
                let s = name.to_str()?;
                s.starts_with("thermal_zone").then(|| e.path())
            })
            .collect();
        zones.sort();

        let mut first_valid: Option<PathBuf> = None;
        for zone in zones {
            let temp_path = zone.join("temp");
            if !read_i64(&temp_path).is_some_and(|v| v > 0) {
                continue;
            }
            if let Some(ztype) = read_trimmed(&zone.join("type"))
                && (ztype.contains("x86_pkg_temp") || ztype.contains("cpu"))
            {
                return Some(temp_path);
            }
            if first_valid.is_none() {
                first_valid = Some(temp_path);
            }
        }
        return first_valid;
    }

    None
}

fn is_drm_card_name(name: &str) -> bool {
    let Some(suffix) = name.strip_prefix("card") else {
        return false;
    };
    !suffix.is_empty() && suffix.bytes().all(|b| b.is_ascii_digit())
}

fn discover_gpu() -> Option<GpuPaths> {
    let Ok(entries) = fs::read_dir("/sys/class/drm") else {
        return None;
    };
    let mut cards: Vec<PathBuf> = entries
        .flatten()
        .filter_map(|e| {
            let fname = e.file_name();
            let s = fname.to_str()?;
            is_drm_card_name(s).then(|| e.path())
        })
        .collect();
    cards.sort();

    for card in cards {
        let dev = card.join("device");
        if !dev.is_dir() {
            continue;
        }
        let busy_path = {
            let p = dev.join("gpu_busy_percent");
            p.exists().then_some(p)
        };
        let vram_used_path = {
            let p = dev.join("mem_info_vram_used");
            p.exists().then_some(p)
        };
        let vram_total_path = {
            let p = dev.join("mem_info_vram_total");
            p.exists().then_some(p)
        };

        let mut temp_edge_path: Option<PathBuf> = None;
        let mut temp_junction_path: Option<PathBuf> = None;
        let mut fan_rpm_path: Option<PathBuf> = None;

        let hwmon_root = dev.join("hwmon");
        if let Ok(hwmons) = fs::read_dir(&hwmon_root) {
            let mut hw_dirs: Vec<PathBuf> = hwmons.flatten().map(|e| e.path()).collect();
            hw_dirs.sort();
            for hw in hw_dirs {
                let temps = hwmon_temp_inputs(&hw);
                if temp_edge_path.is_none() {
                    temp_edge_path = pick_labeled_temp(&temps, &["edge"])
                        .or_else(|| pick_first_valid_temp(&temps));
                }
                if temp_junction_path.is_none() {
                    temp_junction_path = pick_labeled_temp(&temps, &["junction", "hotspot"]);
                }
                if fan_rpm_path.is_none() {
                    let fans = hwmon_fan_inputs(&hw);
                    fan_rpm_path = fans
                        .into_iter()
                        .find(|(_, p)| read_u64(p).is_some())
                        .map(|(_, p)| p);
                }
            }
        }

        let has_metrics = busy_path.is_some()
            || (vram_used_path.is_some() && vram_total_path.is_some())
            || temp_edge_path.is_some();
        if has_metrics {
            return Some(GpuPaths {
                device_dir: dev,
                busy_path,
                vram_used_path,
                vram_total_path,
                temp_edge_path,
                temp_junction_path,
                fan_rpm_path,
            });
        }
    }

    None
}
