#!/usr/bin/env python3
"""
QJRouteMac — macOS 伴生可视化工作台本地服务 (零第三方依赖)
支持:
  - 自动读取 AutoCAD QJPANEL 导出的 v1.2 拓扑快照 (/tmp/qj_route_latest.txt)
  - 可视化电缆清册管理、LVSingleLine CSV / 标准 CSV 一键导入
  - 高性能 Python 2.5D 多约束批量寻路 (含双电源互斥 MutexGroup 与电压降 ΔU%)
  - 桥架填充率热力看板 + 埋管穿管率/弯头校核 + 一键扩容升档
  - 一键导出 5-Sheet 带公式原生 Excel (.xlsx) 报表 (并在 Finder 高亮/下载)
  - 一键生成回写 AutoCAD 的同步文件 (*_qj_sync.csv -> CAD 中运行 QJSYNC)
"""

from __future__ import annotations

import json
import os
import re
import socket
import subprocess
import sys
import threading
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from qj_engine import QJProjectEngine, merge_snapshots, parse_spec_metrics
from qj_xlsx import export_excel_report

LATEST_PTR = "/tmp/qj_route_latest.txt"
LATEST_SNAPSHOT_TMP = "/tmp/qj_route_latest_snapshot.json"
SYNC_LATEST_CSV = "/tmp/qj_route_sync_latest.csv"
PORT_FILE = "/tmp/qj_route_panel.port"
PID_FILE = "/tmp/qj_route_panel.pid"
PANEL_VERSION = "1.2.6"


def decode_acad_unicode(s: str | None) -> str:
    """Decode AutoCAD for Mac \\U+XXXX path/string escapes back to real UTF-8 characters."""
    if not s:
        return ""
    return re.sub(r"\\U\+([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), str(s))


def sanitize_acad_json_text(raw: str) -> str:
    """Convert AutoCAD for Mac MIF \\U+XXXX escapes inside JSON text to valid JSON \\uXXXX escapes."""
    if not raw:
        return raw
    return re.sub(r"(?<!\\)\\U\+([0-9A-Fa-f]{4})", lambda m: "\\u" + m.group(1), raw)


def load_json_with_acad_sanitize(path: str) -> dict[str, Any]:
    """Read a JSON snapshot file safely even when AutoCAD wrote raw \\U+XXXX escapes."""
    with open(path, "r", encoding="utf-8-sig") as f:
        raw = f.read()
    return json.loads(sanitize_acad_json_text(raw))


def resolve_latest_snapshot_path() -> str | None:
    """Find the most recent valid CAD snapshot file, decoding AutoCAD \\U+XXXX paths & checking /tmp mirror."""
    cands: list[str] = []
    if os.path.isfile(LATEST_PTR):
        try:
            raw = open(LATEST_PTR, "r", encoding="utf-8").read().strip()
            if raw:
                cands.append(raw)
                dec = decode_acad_unicode(raw)
                if dec != raw:
                    cands.append(dec)
        except Exception:
            pass
    cands.append(LATEST_SNAPSHOT_TMP)
    # Pick existing files, preferring the newest mtime if both DWG dir copy and /tmp mirror exist
    valid = [p for p in dict.fromkeys(cands) if p and os.path.isfile(p)]
    if not valid:
        return None
    valid.sort(key=lambda p: os.path.getmtime(p), reverse=True)
    return valid[0]


def make_demo_snapshot() -> dict[str, Any]:
    """Built-in realistic industrial + PV demo so the workbench works even before first CAD export."""
    return {
        "schema_version": "1.2",
        "plugin_version": "1.2.0-Mac",
        "dwg_dir": "/tmp/",
        "dwg_base": "QJ_Demo_Project",
        "unit": "mm",
        "k_wave": 1.025,
        "settings": {
            "snap_tol": 150.0, "attach_tol": 3000.0, "el_tol": 0.05,
            "strict_sys": True, "k_wave": 1.025, "round_mode": "0.5",
            "term_head": 0.0, "pipe_weight": 1.15, "trench_wt": 1.02, "drop_weight": 1.30,
        },
        "trays": [
            {"id": "T-001", "sys": "P", "ttype": "CT", "w": 200, "h": 100, "el1": 3.6, "el2": 3.6, "len_m": 18.0, "zone": "1F", "pts": [[0, 0], [18000, 0]]},
            {"id": "T-002", "sys": "E", "ttype": "FT", "w": 200, "h": 100, "el1": 3.6, "el2": 3.6, "len_m": 22.0, "zone": "1F", "pts": [[0, 0], [0, 5000], [18000, 5000], [18000, 0]]},
        ],
        "trenches": [
            {"id": "G-001", "sys": "ALL", "w": 600, "h": 600, "tiers": 2, "el1": -0.8, "el2": -0.8, "len_m": 15.0, "zone": "OUT", "pts": [[18800, 0], [33800, 0]]},
        ],
        "wells": [
            {"id": "DJ-01", "sys": "ALL", "w": 1200, "l": 1200, "h": 1400, "el": -1.2, "extra": 1.5, "x": 18400, "y": 0, "zone": "OUT"},
        ],
        "pipes": [
            {"id": "P-001", "sys": "P", "mat": "SC", "dn": 50, "cnt": 1, "lay": "FC", "el1": -0.1, "el2": -0.1, "len_m": 10.0, "bends": 1, "zone": "OUT", "pts": [[33800, 0], [33800, -4000], [39800, -4000]]},
        ],
        "nodes": [],
        "equipment": [
            {"tag": "AA-01", "eqtype": "AA", "el": 0.0, "reserve": 2.0, "w": 800, "d": 600, "x": 0, "y": -900, "zone": "1F"},
            {"tag": "AL-1F-01", "eqtype": "AL", "el": 1.5, "reserve": 1.2, "w": 450, "d": 300, "x": 6000, "y": 150, "zone": "1F"},
            {"tag": "AP-1F-01", "eqtype": "AP", "el": 1.5, "reserve": 1.5, "w": 550, "d": 350, "x": 12000, "y": 360, "zone": "1F"},
            {"tag": "APE-1F-01", "eqtype": "APE", "el": 1.5, "reserve": 1.5, "w": 550, "d": 350, "x": 18000, "y": 1200, "zone": "1F"},
            {"tag": "AP-OUT-01", "eqtype": "AP", "el": 0.0, "reserve": 1.5, "w": 550, "d": 350, "x": 39800, "y": -4400, "zone": "OUT"},
        ],
        "cables": [
            {"cid": "WP01", "from": "AA-01", "to": "AL-1F-01", "sys": "P", "spec": "ZC-YJV-0.6/1kV-5x16", "cnt": 1, "od": 22.5, "kw": 18.0, "mutex": ""},
            {"cid": "WP02", "from": "AA-01", "to": "AP-1F-01", "sys": "P", "spec": "ZC-YJV-0.6/1kV-4x120+1x70", "cnt": 2, "od": 46.5, "kw": 160.0, "mutex": ""},
            {"cid": "WP03", "from": "AA-01", "to": "AP-OUT-01", "sys": "P", "spec": "ZC-YJV-0.6/1kV-4x95+1x50", "cnt": 1, "od": 42.0, "kw": 110.0, "mutex": ""},
            {"cid": "WE01", "from": "AA-01", "to": "APE-1F-01", "sys": "E", "spec": "WDZN-YJV-0.6/1kV-4x35+1x16", "cnt": 1, "od": 28.0, "kw": 45.0, "mutex": "FIRE-1"},
            {"cid": "WE02", "from": "AA-01", "to": "APE-1F-01", "sys": "E", "spec": "WDZN-YJV-0.6/1kV-4x35+1x16", "cnt": 1, "od": 28.0, "kw": 45.0, "mutex": "FIRE-1"},
        ],
    }


class PanelState:
    def __init__(self, initial_path: str | None = None) -> None:
        self.lock = threading.Lock()
        self.snapshot_path: str | None = None
        self.last_xlsx_path: str | None = None
        self.last_sync_path: str | None = None
        self.is_demo = False
        self.engine = QJProjectEngine(make_demo_snapshot())
        if initial_path and os.path.isfile(initial_path):
            self.load_file(initial_path)
        else:
            latest = resolve_latest_snapshot_path()
            if latest:
                try:
                    self.load_file(latest)
                except Exception:
                    self._init_demo()
            else:
                self._init_demo()

    def _init_demo(self) -> None:
        self.is_demo = True
        self.snapshot_path = None
        self.engine = QJProjectEngine(make_demo_snapshot())
        self.engine.route_all_cables()

    def load_file(self, path: str) -> None:
        snap = load_json_with_acad_sanitize(path)
        if isinstance(snap, dict):
            for k in ("dwg_dir", "dwg_base", "dwg_file"):
                if k in snap and isinstance(snap[k], str):
                    snap[k] = decode_acad_unicode(snap[k])
        self.engine = QJProjectEngine(snap)
        self.snapshot_path = os.path.abspath(path)
        self.is_demo = False

    def load_json_dict(self, snap: dict[str, Any], label: str = "uploaded.json") -> None:
        if isinstance(snap, dict):
            for k in ("dwg_dir", "dwg_base", "dwg_file"):
                if k in snap and isinstance(snap[k], str):
                    snap[k] = decode_acad_unicode(snap[k])
        self.engine = QJProjectEngine(snap)
        self.snapshot_path = label
        self.is_demo = False

    def payload(self) -> dict[str, Any]:
        rep = self.engine.analyze()
        rep["snapshot_path"] = self.snapshot_path or "(内置演示工程 — 运行 QJPANEL 自动加载当前 DWG)"
        rep["dwg_dir"] = decode_acad_unicode(self.engine.data.get("dwg_dir") or "")
        rep["dwg_file"] = decode_acad_unicode(self.engine.data.get("dwg_file") or self.engine.data.get("dwg_base") or "QJRouteMac")
        rep["exported_at"] = self.engine.data.get("exported_at") or ""
        rep["is_demo"] = self.is_demo
        rep["last_xlsx_path"] = self.last_xlsx_path
        rep["last_sync_path"] = self.last_sync_path
        return rep


def _out_dir_and_base(state: PanelState) -> tuple[str, str]:
    b = decode_acad_unicode(state.engine.data.get("dwg_base") or "QJRouteMac")
    d = ""
    cand = decode_acad_unicode(state.engine.data.get("dwg_dir") or "")
    if cand and os.path.isdir(cand):
        d = cand
    if not d and state.snapshot_path and os.path.isdir(os.path.dirname(state.snapshot_path)):
        sn_dir = os.path.dirname(state.snapshot_path)
        if sn_dir != "/tmp":
            d = sn_dir
    if not d:
        d = os.path.expanduser("~/Desktop")
        if not os.path.isdir(d):
            d = "/tmp"
    return d, b


def make_handler(state: PanelState):
    index_path = os.path.join(SCRIPT_DIR, "index.html")

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args: Any) -> None:
            pass

        def _send_json(self, obj: Any, status: int = 200) -> None:
            raw = json.dumps(obj, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(raw)

        def _read_json(self) -> dict[str, Any]:
            n = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(n) if n > 0 else b"{}"
            return json.loads(raw.decode("utf-8"))

        def do_GET(self) -> None:
            if self.path in ("/", "/index.html"):
                with open(index_path, "rb") as f:
                    body = f.read()
                self.send_response(HTTPStatus.OK)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
                return

            if self.path == "/api/version":
                self._send_json({"version": PANEL_VERSION, "pid": os.getpid()})
                return

            if self.path == "/api/state":
                with state.lock:
                    self._send_json(state.payload())
                return

            if self.path == "/api/download-xlsx":
                with state.lock:
                    d, b = _out_dir_and_base(state)
                    out_path = os.path.join(d, f"{b}_QJ工程量报表.xlsx")
                    export_excel_report(state.engine.analyze(), out_path)
                    state.last_xlsx_path = out_path
                    with open(out_path, "rb") as f:
                        data = f.read()
                self.send_response(HTTPStatus.OK)
                self.send_header("Content-Type", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
                self.send_header("Content-Disposition", f'attachment; filename="{b}_QJ_Report.xlsx"')
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return

            self.send_error(HTTPStatus.NOT_FOUND)

        def do_POST(self) -> None:
            try:
                body = self._read_json()
            except Exception as exc:
                self._send_json({"error": f"JSON 解析失败: {exc}"}, 400)
                return

            with state.lock:
                if self.path == "/api/reload":
                    target = resolve_latest_snapshot_path()
                    if not target and state.snapshot_path and os.path.isfile(state.snapshot_path):
                        target = state.snapshot_path
                    if target:
                        try:
                            state.load_file(target)
                            pl = state.payload()
                            self._send_json({"ok": True, "message": f"已加载当前 CAD 图纸快照: {pl.get('dwg_file', os.path.basename(target))}", "state": pl})
                        except Exception as exc:
                            self._send_json({"ok": False, "message": f"快照解析失败 ({os.path.basename(target)}): {exc}", "state": state.payload()}, 500)
                    else:
                        self._send_json({"ok": False, "message": "未找到 CAD 导出的快照文件，请先在 AutoCAD 中运行 QJPANEL 或 QJEXPORT。", "state": state.payload()})
                    return

                if self.path == "/api/load-snapshot":
                    snap = body.get("snapshot")
                    if isinstance(snap, dict):
                        state.load_json_dict(snap, body.get("filename") or "uploaded_snapshot.json")
                        self._send_json({"ok": True, "message": "已载入拓扑快照！", "state": state.payload()})
                    else:
                        self._send_json({"ok": False, "message": "快照格式无效"}, 400)
                    return

                if self.path == "/api/merge-snapshots":
                    items = body.get("snapshots") or []
                    snaps: list[dict[str, Any]] = []
                    for it in items:
                        if isinstance(it, dict) and isinstance(it.get("snapshot"), dict):
                            sn = dict(it["snapshot"])
                            if not sn.get("dwg_base") and it.get("filename"):
                                sn["dwg_base"] = os.path.splitext(str(it["filename"]))[0]
                            snaps.append(sn)
                        elif isinstance(it, dict) and ("cables" in it or "trays" in it):
                            snaps.append(it)
                    if not snaps:
                        self._send_json({"ok": False, "message": "请至少选择 1 份有效的 JSON 快照文件"}, 400)
                        return
                    proj_name = (body.get("project_name") or f"多图合并汇总({len(snaps)}张)").strip()
                    merged = merge_snapshots(snaps, project_name=proj_name)
                    state.load_json_dict(merged, f"{proj_name}.json")
                    self._send_json({
                        "ok": True,
                        "message": f"已合并 {len(snaps)} 张图纸快照: {', '.join(merged.get('source_dwgs', []))}",
                        "state": state.payload(),
                    })
                    return

                if self.path == "/api/cable/upsert":
                    cid = (body.get("cid") or "").strip()
                    ftag = (body.get("from") or "").strip()
                    ttag = (body.get("to") or "").strip()
                    if not (cid and ftag and ttag):
                        self._send_json({"ok": False, "message": "电缆编号、起点、终点不能为空"}, 400)
                        return
                    spec = (body.get("spec") or "ZC-YJV-0.6/1kV-4x25").strip()
                    _, _, est_od, _ = parse_spec_metrics(spec)
                    od = float(body.get("od") or est_od)
                    rec = {
                        "cid": cid, "from": ftag, "to": ttag,
                        "sys": (body.get("sys") or "P").strip().upper(),
                        "spec": spec, "cnt": max(1, int(body.get("cnt") or 1)),
                        "od": od, "mutex": (body.get("mutex") or "").strip(),
                        "kw": float(body.get("kw") or 0.0),
                        "locked": bool(body.get("locked")),
                    }
                    found = False
                    for c in state.engine.data["cables"]:
                        if c.get("cid", "").upper() == cid.upper():
                            c.update(rec)
                            found = True
                            break
                    if not found:
                        rec.update({"l_tray": 0.0, "l_trench": 0.0, "l_pipe": 0.0, "l_vert": 0.0,
                                    "l_drop": 0.0, "l_term": 0.0, "l_well": 0.0, "l_single": 0.0, "l_total": 0.0,
                                    "rids": "", "path": ""})
                        state.engine.data["cables"].append(rec)
                    self._send_json({"ok": True, "message": f"已保存电缆 {cid}", "state": state.payload()})
                    return

                if self.path == "/api/cable/delete":
                    cid = (body.get("cid") or "").strip().upper()
                    state.engine.data["cables"] = [c for c in state.engine.data["cables"] if c.get("cid", "").upper() != cid]
                    self._send_json({"ok": True, "message": f"已删除电缆 {cid}", "state": state.payload()})
                    return

                if self.path == "/api/import-csv":
                    res = state.engine.import_csv_text(body.get("csv_text") or "")
                    r_res = state.engine.route_all_cables()
                    self._send_json({
                        "ok": True,
                        "message": f"导入新增 {res['imported']} 条、更新 {res['updated']} 条；自动寻路成功 {r_res['ok']} 条 / 失败 {r_res['fail']} 条。",
                        "state": state.payload(),
                    })
                    return

                if self.path == "/api/route-all":
                    res = state.engine.route_all_cables(include_locked=bool(body.get("include_locked")))
                    msg = f"批量寻路完成: 成功 {res['ok']} 条 | 锁定跳过 {res['skip']} 条 | 失败 {res['fail']} 条"
                    if res["mutex_conflicts"]:
                        msg += f" | 互斥冲突 {len(res['mutex_conflicts'])} 条"
                    self._send_json({"ok": True, "message": msg, "state": state.payload()})
                    return

                if self.path == "/api/upgrade-all":
                    res = state.engine.apply_auto_upgrades()
                    self._send_json({
                        "ok": True,
                        "message": f"已按国标序列扩容桥架 {res['upgraded_trays']} 段、升档埋管 {res['upgraded_pipes']} 段（点击“生成 CAD 回写”即可同步回图纸）！",
                        "state": state.payload(),
                    })
                    return

                if self.path == "/api/export-xlsx":
                    d, b = _out_dir_and_base(state)
                    out_path = os.path.join(d, f"{b}_QJ工程量报表.xlsx")
                    export_excel_report(state.engine.analyze(), out_path)
                    state.last_xlsx_path = out_path
                    if body.get("reveal") and sys.platform == "darwin":
                        try:
                            subprocess.Popen(["open", "-R", out_path])
                        except Exception:
                            pass
                    self._send_json({"ok": True, "path": out_path, "message": f"已生成 5-Sheet Excel 报表: {out_path}", "state": state.payload()})
                    return

                if self.path == "/api/export-sync":
                    d, b = _out_dir_and_base(state)
                    out_path = os.path.join(d, f"{b}_qj_sync.csv")
                    state.engine.export_cad_sync_csv(out_path)
                    # 同步写入固定纯 ASCII 路径镜像，AutoCAD 中运行 QJSYNC 零弹窗直接更新!
                    try:
                        state.engine.export_cad_sync_csv(SYNC_LATEST_CSV)
                    except Exception:
                        pass
                    state.last_sync_path = out_path
                    self._send_json({
                        "ok": True, "path": out_path,
                        "message": f"已生成 CAD 回写方案（切回 AutoCAD 输入 QJSYNC 即可零弹窗直接更新图纸）！",
                        "state": state.payload(),
                    })
                    return

            self.send_error(HTTPStatus.NOT_FOUND)

    return Handler


def find_free_port(preferred: int = 18765) -> int:
    for port in (preferred, 0):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            try:
                s.bind(("127.0.0.1", port))
                return s.getsockname()[1]
            except OSError:
                continue
    return 0


def main() -> None:
    if len(sys.argv) >= 3 and sys.argv[1] == "--cli-xlsx":
        snap_path = sys.argv[2]
        out_xlsx = sys.argv[3] if len(sys.argv) >= 4 else os.path.splitext(snap_path)[0] + "_QJ工程量报表.xlsx"
        eng = QJProjectEngine(load_json_with_acad_sanitize(snap_path))
        export_excel_report(eng.analyze(), out_xlsx)
        print(out_xlsx)
        return

    init_snap = sys.argv[1] if len(sys.argv) >= 2 and os.path.isfile(sys.argv[1]) else None
    state = PanelState(init_snap)
    port = find_free_port(18765)
    server = ThreadingHTTPServer(("127.0.0.1", port), make_handler(state))
    try:
        with open(PORT_FILE, "w", encoding="utf-8") as pf:
            pf.write(str(port))
        with open(PID_FILE, "w", encoding="utf-8") as pidf:
            pidf.write(str(os.getpid()))
    except OSError:
        pass
    url = f"http://127.0.0.1:{port}/"
    print(f"[QJRoutePanel] macOS 伴生工作台已启动: {url}")
    if "--no-browser" not in sys.argv:
        threading.Timer(0.35, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        try:
            if os.path.isfile(PORT_FILE) and open(PORT_FILE, "r", encoding="utf-8").read().strip() == str(port):
                os.remove(PORT_FILE)
            if os.path.isfile(PID_FILE) and open(PID_FILE, "r", encoding="utf-8").read().strip() == str(os.getpid()):
                os.remove(PID_FILE)
        except OSError:
            pass


if __name__ == "__main__":
    main()
