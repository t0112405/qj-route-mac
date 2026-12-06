#!/usr/bin/env python3
"""
QJRouteMac — Phase 3 Python 高性能 2.5D 多约束路由引擎与工程校核核心
特性:
  - 100% 兼容 QJRouteMac.lsp v1.2 拓扑规则 (桥架/电缆沟/电缆井/埋管/竖井/外壁T接/设备直连)
  - heapq 毫秒级 Dijkstra 寻路，支持 500+ 回路秒级批量重算
  - 双电源/消防主备回路物理分离 (MutexGroup 互斥路由 + 冲突告警)
  - 国标电缆外径/截面智能识别 + 基于真实路径长度的电压降 ΔU% 验算
  - 桥架填充率热力分析与自动扩容、埋管穿管率/1.5D/弯头限值校核与管径反推
  - 原生兼容标准 CSV 及 LVSingleLine.lsp 导出回路表一键导入
  - 一键生成回写 AutoCAD 的 ASCII 安全同步指令文件 (*_qj_sync.csv -> QJSYNC)
"""

from __future__ import annotations

import csv
import heapq
import io
import json
import math
import os
import re
from typing import Any


TRAY_STD_SIZES = [
    (100, 50), (100, 100), (150, 100), (200, 100), (200, 150),
    (300, 100), (300, 150), (400, 150), (400, 200),
    (500, 200), (600, 200), (800, 200), (1000, 200),
]

DN_LIST = [20, 25, 32, 40, 50, 65, 80, 100, 125, 150, 200]
DN_INNER = {
    20: 18.0, 25: 23.0, 32: 30.0, 40: 37.0, 50: 48.0,
    65: 62.0, 80: 76.0, 100: 96.0, 125: 120.0, 150: 145.0, 200: 195.0,
}

# 国标常见电力/控制/光伏电缆估算外径 (mm)
SPEC_OD_TABLE = [
    (4, 240, 63.0), (4, 185, 56.0), (4, 150, 51.0), (4, 120, 46.5),
    (4, 95, 42.0), (4, 70, 37.0), (4, 50, 32.0), (4, 35, 28.0),
    (4, 25, 24.5), (5, 16, 22.5), (5, 10, 19.5), (5, 6, 16.5),
    (5, 4, 14.5), (3, 4, 12.5), (3, 2.5, 11.0), (2, 4, 11.0), (1, 4, 6.2),
]


def parse_spec_metrics(spec: str) -> tuple[int, float, float, bool]:
    """Return (cores, main_section_mm2, est_od_mm, is_aluminum)."""
    s = (spec or "").upper()
    is_al = ("YJLH" in s) or ("VLHV" in s) or ("YJLV" in s) or ("VLV" in s) or ("AL" in s)
    m = re.search(r"(\d+)\s*[X×*]\s*(\d+(?:\.\d+)?)", s)
    if not m:
        return (4, 10.0, 20.0, is_al)
    cores = int(m.group(1))
    sec = float(m.group(2))
    # Estimate OD
    best_od = None
    for c_ref, s_ref, od_ref in SPEC_OD_TABLE:
        if cores == c_ref and abs(sec - s_ref) < 0.1:
            best_od = od_ref
            break
    if best_od is None:
        # Smooth empirical formula for multi-core XLPE cables
        d_core = math.sqrt(max(1.0, sec) * 4.0 / math.pi) * 1.35 + 1.8
        factor = 1.0 if cores == 1 else (2.0 if cores == 2 else (2.16 if cores == 3 else (2.42 if cores == 4 else 2.7)))
        best_od = round(d_core * factor + 4.2, 1)
    return (cores, sec, best_od, is_al)


def dist2d(a: tuple[float, float], b: tuple[float, float]) -> float:
    return math.hypot(b[0] - a[0], b[1] - a[1])


def pt_box_dist(p: tuple[float, float], ctr: tuple[float, float], hw: float, hd: float) -> float:
    dx = max(0.0, abs(p[0] - ctr[0]) - hw)
    dy = max(0.0, abs(p[1] - ctr[1]) - hd)
    return math.hypot(dx, dy)


def pt_seg_proj(p: tuple[float, float], a: tuple[float, float], b: tuple[float, float]) -> tuple[float, float, tuple[float, float]]:
    dx, dy = b[0] - a[0], b[1] - a[1]
    l2 = dx * dx + dy * dy
    if l2 <= 1e-9:
        return (dist2d(p, a), 0.0, a)
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / l2))
    q = (a[0] + t * dx, a[1] + t * dy)
    return (dist2d(p, q), t, q)


def seg_seg_int(a1, a2, b1, b2, eps=0.002):
    dax, day = a2[0] - a1[0], a2[1] - a1[1]
    dbx, dby = b2[0] - b1[0], b2[1] - b1[1]
    det = dax * dby - day * dbx
    if abs(det) < 1e-9:
        return None
    dpx, dpy = b1[0] - a1[0], b1[1] - a1[1]
    t1 = (dpx * dby - dpy * dbx) / det
    t2 = (dpx * day - dpy * dax) / det
    if -eps <= t1 <= 1.0 + eps and -eps <= t2 <= 1.0 + eps:
        return (t1, t2, (a1[0] + t1 * dax, a1[1] + t1 * day))
    return None


def poly_total_len(pts: list[tuple[float, float]]) -> float:
    return sum(dist2d(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def poly_bend_count(pts: list[tuple[float, float]]) -> int:
    bends = 0
    acc = 0.0
    sgn = 0
    for i in range(1, len(pts) - 1):
        p0, p1, p2 = pts[i - 1], pts[i], pts[i + 1]
        d1, d2 = dist2d(p0, p1), dist2d(p1, p2)
        if d1 <= 1.0 or d2 <= 1.0:
            continue
        u1 = ((p1[0] - p0[0]) / d1, (p1[1] - p0[1]) / d1)
        u2 = ((p2[0] - p1[0]) / d2, (p2[1] - p1[1]) / d2)
        dot = max(-1.0, min(1.0, u1[0] * u2[0] + u1[1] * u2[1]))
        crs = u1[0] * u2[1] - u1[1] * u2[0]
        ang = math.atan2(abs(crs), dot)
        if ang > 0.035:
            cur_s = 1 if crs >= 0 else -1
            if sgn == 0 or sgn == cur_s:
                acc += ang
                sgn = cur_s
            else:
                if acc >= 0.436:
                    bends += max(1, int((acc + 0.785) / 1.5708))
                acc = ang
                sgn = cur_s
        else:
            if acc >= 0.436:
                bends += max(1, int((acc + 0.785) / 1.5708))
            acc = 0.0
            sgn = 0
    if acc >= 0.436:
        bends += max(1, int((acc + 0.785) / 1.5708))
    return bends


def pipe_max_len_by_bends(bends: int) -> float:
    if bends <= 0:
        return 30.0
    if bends == 1:
        return 20.0
    if bends == 2:
        return 15.0
    return 8.0


def recommend_tray_size(used_area: float, sys_: str, cur_w: float, cur_h: float) -> tuple[int, int, float]:
    tgt = 45.0 if (sys_ or "P").upper() == "C" else 35.0
    best = (1000, 200, 100.0 * used_area / 200000.0)
    for sw, sh in TRAY_STD_SIZES:
        pct = 100.0 * used_area / max(1.0, sw * sh)
        if sw >= cur_w and sh >= cur_h and pct <= tgt:
            return (sw, sh, pct)
        best = (sw, sh, pct)
    return best


def recommend_pipe_dn(used_area: float, max_od: float, pcnt: int, cur_dn: float) -> tuple[int, float]:
    best = (200, 0.0)
    for dn in DN_LIST:
        din = DN_INNER.get(dn, dn * 0.92)
        area = max(1, pcnt) * math.pi * 0.25 * din * din
        pct = 100.0 * used_area / max(1.0, area)
        if dn >= cur_dn and pct <= 40.0 and din >= 1.5 * max_od:
            return (dn, pct)
        best = (dn, pct)
    return best


def apply_round(val: float, mode: str = "0.5") -> float:
    if mode == "1.0":
        return float(math.ceil(val - 1e-4))
    if mode == "0.5":
        return 0.5 * math.ceil(val * 2.0 - 1e-4)
    return round(val, 1)


def calc_voltage_drop_pct(spec: str, sys_: str, length_m: float, cnt: int, kw: float, pf: float = 0.85, volt: float | None = None) -> float | None:
    """Calculate voltage drop ΔU% per GB/T & Industrial Power Supply Handbook (4th ed.),
    including both conductor resistance R0*cosφ and AC cable inductive reactance X0*sinφ."""
    if not kw or kw <= 0 or length_m <= 0:
        return None
    cores, sec, _, is_al = parse_spec_metrics(spec)
    n_par = max(1, cnt)
    pfv = max(0.1, min(1.0, float(pf or 0.85)))
    # 70°C working temperature resistivity (ohm*mm2/m)
    rho = 0.030 if is_al else 0.0185
    r0_per_m = (rho / max(1.0, sec)) / n_par
    # Standard multi-core XLPE cable inductive reactance X0 (ohm/m), divided by parallel runs
    x0_km = 0.085 if sec <= 16.0 else (0.080 if sec <= 70.0 else 0.075)
    x0_per_m = (x0_km * 0.001) / n_par
    sin_phi = math.sqrt(max(0.0, 1.0 - pfv * pfv))
    su = (sys_ or "P").upper()
    u = float(volt) if (volt and volt > 0) else (1000.0 if su == "DC" else (220.0 if (cores <= 3 and kw <= 10.0) else 380.0))
    if su == "DC" or abs(u - 1000.0) <= 50.0:
        i_load = (kw * 1000.0) / u
        du = 2.0 * i_load * length_m * r0_per_m
        return round(100.0 * du / u, 2)
    if abs(u - 220.0) <= 20.0:
        # Single-phase 220V
        i_load = (kw * 1000.0) / (u * pfv)
        du = 2.0 * i_load * length_m * (r0_per_m * pfv + x0_per_m * sin_phi)
        return round(100.0 * du / u, 2)
    # Three-phase 380V / 10kV
    i_load = (kw * 1000.0) / (math.sqrt(3.0) * u * pfv)
    du = math.sqrt(3.0) * i_load * length_m * (r0_per_m * pfv + x0_per_m * sin_phi)
    return round(100.0 * du / u, 2)


def sys_compat(cab_sys: str | None, route_sys: str | None, strict: bool = True) -> bool:
    cs = (cab_sys or "").upper()
    rs = (route_sys or "").upper()
    if not cs or cs == "ALL" or not strict:
        return True
    if not rs or rs == "ALL":
        return True
    return cs == rs


def common_sys(s1: str, s2: str, strict: bool = True) -> str | None:
    a, b = (s1 or "ALL").upper(), (s2 or "ALL").upper()
    if a in ("", "ALL"):
        return b or "ALL"
    if b in ("", "ALL"):
        return a or "ALL"
    if a == b:
        return a
    return "ALL" if not strict else None


class QJProjectEngine:
    """In-memory 2.5D electrical routing & engineering audit engine."""

    def __init__(self, snapshot: dict[str, Any]) -> None:
        self.data = json.loads(json.dumps(snapshot))  # deep copy
        self.data.setdefault("trays", [])
        self.data.setdefault("trenches", [])
        self.data.setdefault("wells", [])
        self.data.setdefault("pipes", [])
        self.data.setdefault("nodes", [])
        self.data.setdefault("equipment", [])
        self.data.setdefault("cables", [])
        st = self.data.setdefault("settings", {})
        st.setdefault("snap_tol", 150.0)
        st.setdefault("attach_tol", 3000.0)
        st.setdefault("el_tol", 0.05)
        st.setdefault("strict_sys", True)
        st.setdefault("k_wave", float(self.data.get("k_wave", 1.025)))
        st.setdefault("round_mode", "0.5")
        st.setdefault("term_head", 0.0)
        st.setdefault("pipe_weight", 1.15)
        st.setdefault("trench_wt", 1.02)
        st.setdefault("drop_weight", 1.30)

        # Normalize optional cable fields
        for c in self.data["cables"]:
            c.setdefault("mutex", "")
            c.setdefault("kw", 0.0)
            c.setdefault("locked", False)
            c.setdefault("rids", "")
            c.setdefault("path", "")
            if not c.get("od"):
                _, _, est_od, _ = parse_spec_metrics(c.get("spec", ""))
                c["od"] = est_od

    def _build_graph(self):
        st = self.data["settings"]
        snap_tol = float(st["snap_tol"])
        attach_tol = float(st["attach_tol"])
        el_tol = float(st["el_tol"])
        strict = bool(st["strict_sys"])
        w_tol = snap_tol + 450.0

        # 1. Raw segments
        raw_segs = []
        for kind, key, def_sys, def_w, def_el in [
            ("TRAY", "trays", "P", 300.0, 3.6),
            ("TRENCH", "trenches", "ALL", 600.0, -0.8),
            ("PIPE", "pipes", "P", 50.0, -0.1),
        ]:
            for item in self.data[key]:
                pts_raw = item.get("pts") or []
                pts = [(float(p[0]), float(p[1])) for p in pts_raw]
                if len(pts) < 2:
                    continue
                rid = item.get("id", "")
                sys_ = (item.get("sys") or def_sys).upper()
                w = float(item.get("dn" if kind == "PIPE" else "w", def_w))
                el1 = float(item.get("el1", def_el))
                el2 = float(item.get("el2", el1))
                zone = item.get("zone", "1F")
                tot_len = max(1e-6, poly_total_len(pts))
                acc = 0.0
                for k in range(len(pts) - 1):
                    p1, p2 = pts[k], pts[k + 1]
                    d = dist2d(p1, p2)
                    if d > 1e-3:
                        e1 = el1 + (acc / tot_len) * (el2 - el1)
                        e2 = el1 + ((acc + d) / tot_len) * (el2 - el1)
                        raw_segs.append({
                            "sidx": len(raw_segs), "mode": kind, "id": rid, "sys": sys_,
                            "w": w, "p1": p1, "p2": p2, "d": d, "e1": e1, "e2": e2, "zone": zone,
                        })
                        acc += d

        splits: dict[int, list[float]] = {s["sidx"]: [0.0, 1.0] for s in raw_segs}
        junc_bridges = []
        well_bridges = []
        eq_direct = []

        # 2a. Segment-segment junctions & X-crossings
        n_seg = len(raw_segs)
        for i in range(n_seg):
            sa = raw_segs[i]
            for j in range(i + 1, n_seg):
                sb = raw_segs[j]
                cs = common_sys(sa["sys"], sb["sys"], strict)
                if not cs:
                    continue
                for ep_pt, ep_el in [(sb["p1"], sb["e1"]), (sb["p2"], sb["e2"])]:
                    d, tv, q = pt_seg_proj(ep_pt, sa["p1"], sa["p2"])
                    if d <= 0.5 * sa["w"] + snap_tol:
                        if 1e-6 < tv < 0.999999:
                            splits[sa["sidx"]].append(tv)
                        ea = sa["e1"] + tv * (sa["e2"] - sa["e1"])
                        jm = sa["mode"] if sa["mode"] == sb["mode"] and sa["mode"] in ("TRAY", "TRENCH") else "PIPE"
                        junc_bridges.append((ep_pt, ep_el, q, ea, cs, jm, sb["zone"], sa["zone"]))
                for ep_pt, ep_el in [(sa["p1"], sa["e1"]), (sa["p2"], sa["e2"])]:
                    d, tv, q = pt_seg_proj(ep_pt, sb["p1"], sb["p2"])
                    if d <= 0.5 * sb["w"] + snap_tol:
                        if 1e-6 < tv < 0.999999:
                            splits[sb["sidx"]].append(tv)
                        eb = sb["e1"] + tv * (sb["e2"] - sb["e1"])
                        jm = sa["mode"] if sa["mode"] == sb["mode"] and sa["mode"] in ("TRAY", "TRENCH") else "PIPE"
                        junc_bridges.append((ep_pt, ep_el, q, eb, cs, jm, sa["zone"], sb["zone"]))
                intr = seg_seg_int(sa["p1"], sa["p2"], sb["p1"], sb["p2"])
                if intr:
                    ea = sa["e1"] + intr[0] * (sa["e2"] - sa["e1"])
                    eb = sb["e1"] + intr[1] * (sb["e2"] - sb["e1"])
                    lim = 0.30 if (sa["mode"] == "TRENCH" or sb["mode"] == "TRENCH") else el_tol
                    if abs(ea - eb) <= lim:
                        splits[sa["sidx"]].append(intr[0])
                        splits[sb["sidx"]].append(intr[1])

        # 2b. Wells & Nodes
        for w_idx, w in enumerate(self.data["wells"]):
            wpt = (float(w.get("x", 0)), float(w.get("y", 0)))
            ww, wl = float(w.get("w", 1200)), float(w.get("l", 1200))
            wsys = (w.get("sys") or "ALL").upper()
            for sa in raw_segs:
                cs = common_sys(wsys, sa["sys"], strict)
                if not cs:
                    continue
                _, tv, q = pt_seg_proj(wpt, sa["p1"], sa["p2"])
                cand_p, cand_t = q, tv
                cand_d = max(0.0, pt_box_dist(q, wpt, 0.5 * ww, 0.5 * wl) - 0.5 * sa["w"])
                for ep_p, ep_t in [(sa["p1"], 0.0), (sa["p2"], 1.0)]:
                    dd = max(0.0, pt_box_dist(ep_p, wpt, 0.5 * ww, 0.5 * wl) - 0.5 * sa["w"])
                    if dd < cand_d:
                        cand_d, cand_p, cand_t = dd, ep_p, ep_t
                if cand_d <= w_tol:
                    if 1e-6 < cand_t < 0.999999:
                        splits[sa["sidx"]].append(cand_t)
                    ea = sa["e1"] + cand_t * (sa["e2"] - sa["e1"])
                    well_bridges.append((w_idx, cand_p, ea, cs, sa["zone"]))

        for nd in self.data["nodes"]:
            npt = (float(nd.get("x", 0)), float(nd.get("y", 0)))
            for sa in raw_segs:
                d, tv, _ = pt_seg_proj(npt, sa["p1"], sa["p2"])
                if 1e-6 < tv < 0.999999 and d <= 0.5 * sa["w"] + snap_tol:
                    splits[sa["sidx"]].append(tv)

        # 2c. Equipment direct attach
        for eq_idx, eq in enumerate(self.data["equipment"]):
            ept = (float(eq.get("x", 0)), float(eq.get("y", 0)))
            ehw, ehd = 0.5 * float(eq.get("w", 500)), 0.5 * float(eq.get("d", 400))
            for sa in raw_segs:
                _, tv, q = pt_seg_proj(ept, sa["p1"], sa["p2"])
                dd = max(0.0, pt_box_dist(q, ept, ehw, ehd) - 0.5 * sa["w"])
                if dd <= attach_tol:
                    if 1e-6 < tv < 0.999999:
                        splits[sa["sidx"]].append(tv)
                    ea = sa["e1"] + tv * (sa["e2"] - sa["e1"])
                    eq_direct.append((eq_idx, q, ea, sa["sys"], sa["zone"]))

        # 3. Build vertices & edges
        nodes_g: list[dict] = []
        adj: dict[int, list[dict]] = {}
        rad_map: dict[int, float] = {}

        def intern_or_add(pt, el, zone, rad):
            for gn in nodes_g:
                if dist2d(pt, gn["pt"]) <= snap_tol and abs(el - gn["el"]) <= el_tol:
                    if rad > rad_map.get(gn["vid"], 0.0):
                        rad_map[gn["vid"]] = rad
                    return gn["vid"]
            vid = len(nodes_g)
            nodes_g.append({"vid": vid, "pt": pt, "el": float(el), "zone": zone})
            adj[vid] = []
            rad_map[vid] = float(rad)
            return vid

        def find_route_node(pt, el, max_vid):
            best_v, best_d = None, 1e18
            for gn in nodes_g:
                if gn["vid"] < max_vid and abs(el - gn["el"]) <= el_tol:
                    d = dist2d(pt, gn["pt"])
                    if d <= snap_tol and d < best_d:
                        best_d, best_v = d, gn["vid"]
            return best_v

        def add_edge(u, v, mode, rid, sys_, lh, lv, extra=0.0):
            if u == v:
                return
            adj[u].append({"to": v, "mode": mode, "rid": rid, "sys": sys_, "lh": lh, "lv": lv, "extra": extra})
            adj[v].append({"to": u, "mode": mode, "rid": rid, "sys": sys_, "lh": lh, "lv": lv, "extra": extra})

        for sa in raw_segs:
            tlist = sorted(splits[sa["sidx"]])
            prev_t = tlist[0]
            for cur_t in tlist[1:]:
                if cur_t - prev_t > 1e-6:
                    pa = (sa["p1"][0] + (sa["p2"][0] - sa["p1"][0]) * prev_t, sa["p1"][1] + (sa["p2"][1] - sa["p1"][1]) * prev_t)
                    pb = (sa["p1"][0] + (sa["p2"][0] - sa["p1"][0]) * cur_t, sa["p1"][1] + (sa["p2"][1] - sa["p1"][1]) * cur_t)
                    ea = sa["e1"] + prev_t * (sa["e2"] - sa["e1"])
                    eb = sa["e1"] + cur_t * (sa["e2"] - sa["e1"])
                    v1 = intern_or_add(pa, ea, sa["zone"], 0.5 * sa["w"])
                    v2 = intern_or_add(pb, eb, sa["zone"], 0.5 * sa["w"])
                    add_edge(v1, v2, sa["mode"], sa["id"], sa["sys"], 0.001 * dist2d(pa, pb), abs(eb - ea))
                    prev_t = cur_t

        for jb in junc_bridges:
            v1 = intern_or_add(jb[0], jb[1], jb[6], 0.0)
            v2 = intern_or_add(jb[2], jb[3], jb[7], 0.0)
            add_edge(v1, v2, jb[5], "JUNC", jb[4], 0.001 * dist2d(jb[0], jb[2]), abs(jb[1] - jb[3]))

        # 4. Same XY different EL vertical connections
        nv = len(nodes_g)
        for i in range(nv):
            for j in range(i + 1, nv):
                if dist2d(nodes_g[i]["pt"], nodes_g[j]["pt"]) <= snap_tol and abs(nodes_g[i]["el"] - nodes_g[j]["el"]) > el_tol:
                    add_edge(i, j, "VERT", "VERT", "ALL", 0.0, abs(nodes_g[i]["el"] - nodes_g[j]["el"]))

        # 5a. Cable Wells
        for w_idx, w in enumerate(self.data["wells"]):
            wpt = (float(w.get("x", 0)), float(w.get("y", 0)))
            ww, wl = float(w.get("w", 1200)), float(w.get("l", 1200))
            wel = float(w.get("el", -1.2))
            wextra = float(w.get("extra", 1.5))
            wsys = (w.get("sys") or "ALL").upper()
            wid = w.get("id", f"DJ-{w_idx+1:02d}")
            vid1 = len(nodes_g)
            nodes_g.append({"vid": vid1, "pt": wpt, "el": wel, "zone": w.get("zone", "OUT")})
            adj[vid1] = []
            rad_map[vid1] = 0.5 * max(ww, wl)
            attached = set()
            for wb in well_bridges:
                if wb[0] != w_idx:
                    continue
                vid2 = find_route_node(wb[1], wb[2], vid1)
                if vid2 is not None and vid2 not in attached:
                    attached.add(vid2)
                    add_edge(vid1, vid2, "WELL", wid, wb[3], 0.001 * dist2d(wpt, wb[1]), abs(wel - wb[2]), 0.5 * wextra)
            for gn in nodes_g:
                if gn["vid"] != vid1 and gn["vid"] not in attached:
                    dd = max(0.0, pt_box_dist(gn["pt"], wpt, 0.5 * ww, 0.5 * wl) - rad_map.get(gn["vid"], 0.0))
                    if dd <= w_tol:
                        attached.add(gn["vid"])
                        add_edge(vid1, gn["vid"], "WELL", wid, wsys, 0.001 * dist2d(wpt, gn["pt"]), abs(wel - gn["el"]), 0.5 * wextra)

        # 5b. Nodes (Risers/Drops/Trans/JB)
        rlist = []
        for nd in self.data["nodes"]:
            npt = (float(nd.get("x", 0)), float(nd.get("y", 0)))
            ntype = (nd.get("ntype") or "RISER").upper()
            portal = (nd.get("portal") or "").upper()
            nsys = (nd.get("sys") or "ALL").upper()
            nel1 = float(nd.get("el1", 3.6))
            nel2 = float(nd.get("el2", nel1))
            extra = float(nd.get("extra", 0.0))
            nzone = nd.get("zone", "1F")
            rid = portal or nd.get("id", "NODE")
            v1 = intern_or_add(npt, nel1, nzone, 0.0)
            if ntype in ("DROP", "TRANS") and abs(nel1 - nel2) > el_tol:
                v2 = intern_or_add(npt, nel2, nzone, 0.0)
                add_edge(v1, v2, "VERT", rid, nsys, 0.0, abs(nel1 - nel2), extra)
            for gn in nodes_g:
                if gn["vid"] != v1 and dist2d(npt, gn["pt"]) <= snap_tol + 250.0:
                    add_edge(v1, gn["vid"], "WELL" if ntype == "WELL" else "VERT", rid, nsys,
                             0.001 * dist2d(npt, gn["pt"]), abs(nel1 - gn["el"]), 0.5 * extra)
            if ntype == "RISER" and portal:
                rlist.append((portal, v1, nel1, nsys))

        for i in range(len(rlist)):
            for j in range(i + 1, len(rlist)):
                if rlist[i][0] == rlist[j][0]:
                    add_edge(rlist[i][1], rlist[j][1], "RISER", rlist[i][0], rlist[i][3], 0.0, abs(rlist[i][2] - rlist[j][2]))

        route_vid_limit = len(nodes_g)
        v_sys_map: dict[int, set[str]] = {}
        for v in range(route_vid_limit):
            v_sys_map[v] = {ed["sys"] for ed in adj[v] if ed["mode"] != "VERT"}

        # 6. Equipment
        eq_vmap: dict[str, tuple[int, dict]] = {}
        for eq_idx, eq in enumerate(self.data["equipment"]):
            tag = (eq.get("tag") or "").strip().upper()
            ept = (float(eq.get("x", 0)), float(eq.get("y", 0)))
            eel = float(eq.get("el", 0.0))
            ehw, ehd = 0.5 * float(eq.get("w", 500)), 0.5 * float(eq.get("d", 400))
            vid1 = len(nodes_g)
            nodes_g.append({"vid": vid1, "pt": ept, "el": eel, "zone": eq.get("zone", "1F")})
            adj[vid1] = []
            eq_vmap[tag] = (vid1, eq)
            attached = set()

            for da in eq_direct:
                if da[0] != eq_idx:
                    continue
                vid2 = find_route_node(da[1], da[2], route_vid_limit)
                if vid2 is not None and vid2 not in attached:
                    attached.add(vid2)
                    lh = 0.001 * (abs(da[1][0] - ept[0]) + abs(da[1][1] - ept[1]))
                    add_edge(vid1, vid2, "ATTACH", f"DROP-{tag}", da[3], lh, abs(eel - da[2]))

            for gn in nodes_g[:route_vid_limit]:
                if gn["vid"] in attached:
                    continue
                dd = max(0.0, pt_box_dist(gn["pt"], ept, ehw, ehd) - rad_map.get(gn["vid"], 0.0))
                if dd <= attach_tol:
                    attached.add(gn["vid"])
                    vsyss = v_sys_map.get(gn["vid"], set())
                    asys = "ALL" if (not vsyss or "ALL" in vsyss or len(vsyss) > 1) else next(iter(vsyss))
                    lh = 0.001 * (abs(gn["pt"][0] - ept[0]) + abs(gn["pt"][1] - ept[1]))
                    add_edge(vid1, gn["vid"], "ATTACH", f"DROP-{tag}", asys, lh, abs(eel - gn["el"]))

        return nodes_g, adj, eq_vmap, route_vid_limit

    def _dijkstra(self, adj, start_v, goal_v, cab_sys, avoid_ids: set[str], route_vid_limit: int):
        st = self.data["settings"]
        strict = bool(st["strict_sys"])
        w_pipe = float(st["pipe_weight"])
        w_tr = float(st["trench_wt"])
        w_drop = float(st["drop_weight"])

        dist = {start_v: 0.0}
        prev: dict[int, tuple[int, dict]] = {}
        pq = [(0.0, start_v)]
        visited = set()

        while pq:
            d_cur, u = heapq.heappop(pq)
            if u in visited:
                continue
            visited.add(u)
            if u == goal_v:
                break
            for ed in adj.get(u, []):
                to_v = ed["to"]
                if to_v in visited:
                    continue
                if to_v >= route_vid_limit and to_v != goal_v:
                    continue
                if not sys_compat(cab_sys, ed["sys"], strict):
                    continue
                if ed["rid"].upper() in avoid_ids:
                    continue
                mode = ed["mode"]
                wm = 1.0 if mode == "TRAY" else (w_tr if mode == "TRENCH" else (w_pipe if mode == "PIPE" else (w_drop if mode == "ATTACH" else 1.0)))
                cost = ed["lh"] * wm + ed["lv"] * 1.05 + ed["extra"] + (0.05 if mode == "ATTACH" else 0.0)
                nd = d_cur + cost
                if nd < dist.get(to_v, 1e18):
                    dist[to_v] = nd
                    prev[to_v] = (u, ed)
                    heapq.heappush(pq, (nd, to_v))

        if goal_v not in prev:
            return None
        path = []
        u = goal_v
        while u != start_v:
            pu, ed = prev[u]
            path.append(ed)
            u = pu
        path.reverse()
        return path

    def route_all_cables(self, include_locked: bool = False) -> dict[str, Any]:
        """Run high-speed 2.5D multi-constraint routing with MutexGroup separation."""
        nodes_g, adj, eq_vmap, rv_lim = self._build_graph()
        st = self.data["settings"]
        k_wave = float(st["k_wave"])
        round_mode = str(st["round_mode"])
        term_head = float(st["term_head"])

        mutex_used: dict[str, set[str]] = {}
        mutex_conflicts: list[tuple[str, str]] = []
        ok_cnt = 0
        fail_cnt = 0
        skip_cnt = 0

        for cab in self.data["cables"]:
            if cab.get("locked") and not include_locked:
                skip_cnt += 1
                continue
            ftag = (cab.get("from") or "").strip().upper()
            ttag = (cab.get("to") or "").strip().upper()
            csys = (cab.get("sys") or "P").strip().upper()
            cnt = max(1, int(cab.get("cnt", 1)))
            mtx = (cab.get("mutex") or "").strip().upper()

            if ftag not in eq_vmap or ttag not in eq_vmap:
                cab["route_error"] = f"缺少设备: {ftag if ftag not in eq_vmap else ''} {ttag if ttag not in eq_vmap else ''}".strip()
                fail_cnt += 1
                continue

            fv, feq = eq_vmap[ftag]
            tv, teq = eq_vmap[ttag]
            avoid = set(mutex_used.get(mtx, set())) if mtx else set()
            edges = self._dijkstra(adj, fv, tv, csys, avoid, rv_lim)

            # If mutex avoidance blocked routing, retry without mutex and record conflict!
            if edges is None and avoid:
                edges = self._dijkstra(adj, fv, tv, csys, set(), rv_lim)
                if edges is not None:
                    mutex_conflicts.append((cab.get("cid", ""), mtx))
                    cab["mutex_conflict"] = True
                else:
                    cab["mutex_conflict"] = False
            else:
                cab["mutex_conflict"] = False

            if edges is None:
                cab["route_error"] = "无法连通(存在路由断口、孤岛设备或强弱电系统隔离)"
                fail_cnt += 1
                continue

            cab.pop("route_error", None)
            l_tray = l_trench = l_pipe = l_vert = l_drop = l_well = 0.0
            rids: list[str] = []
            for ed in edges:
                m = ed["mode"]
                if m == "TRAY":
                    l_tray += ed["lh"]
                elif m == "TRENCH":
                    l_trench += ed["lh"]
                elif m == "PIPE":
                    l_pipe += ed["lh"]
                elif m == "ATTACH":
                    l_drop += ed["lh"]
                elif m == "WELL":
                    l_pipe += ed["lh"]
                    l_well += ed["extra"]
                l_vert += ed["lv"]
                rid = ed["rid"]
                if rid not in ("VERT", "JUNC") and not rid.startswith("DROP-"):
                    if not rids or rids[-1] != rid:
                        rids.append(rid)

            l_term = float(feq.get("reserve", 1.5)) + float(teq.get("reserve", 1.5)) + 2.0 * term_head
            l_net = l_tray + l_trench + l_pipe + l_vert + l_drop + l_term + l_well
            l_single = apply_round(l_net * k_wave, round_mode)
            l_total = round(l_single * cnt, 2)

            # Standard-floor RISER array multiplier (radial vs trunk)
            rep_cnt = 1
            rep_step = 0.0
            rep_feed = "RADIAL"
            std_zone = ""
            rids_upper = {r.upper() for r in rids}
            for nd in self.data.get("nodes", []):
                if (nd.get("ntype") or "").upper() == "RISER":
                    pk = (nd.get("portal") or "").strip().upper()
                    if pk and pk in rids_upper:
                        rc = max(1, int(nd.get("repcnt", 1) or 1))
                        if rc > rep_cnt:
                            rep_cnt = rc
                            rep_step = float(nd.get("step", 3.0) or 3.0)
                            rep_feed = (nd.get("feed") or "RADIAL").strip().upper()
                            std_zone = (nd.get("zone") or "").strip()
            if rep_cnt > 1:
                if rep_feed == "TRUNK":
                    l_single = apply_round((l_net * k_wave) + k_wave * rep_step * (rep_cnt - 1), round_mode)
                    l_total = round(l_single * cnt, 2)
                else:
                    l_total = round(cnt * (rep_cnt * l_single + k_wave * rep_step * rep_cnt * (rep_cnt - 1) * 0.5), 2)

            cab["repcnt"] = rep_cnt
            cab["repstep"] = round(rep_step, 2)
            cab["feed"] = rep_feed
            cab["stdzone"] = std_zone
            cab["l_tray"] = round(l_tray, 2)
            cab["l_trench"] = round(l_trench, 2)
            cab["l_pipe"] = round(l_pipe, 2)
            cab["l_vert"] = round(l_vert, 2)
            cab["l_drop"] = round(l_drop, 2)
            cab["l_term"] = round(l_term, 2)
            cab["l_well"] = round(l_well, 2)
            cab["l_single"] = round(l_single, 2)
            cab["l_total"] = l_total
            cab["rids"] = ",".join(rids)
            cab["path"] = "->".join([ftag] + rids + [ttag])

            if mtx:
                used_set = mutex_used.setdefault(mtx, set())
                for r in rids:
                    used_set.add(r.upper())
            ok_cnt += 1

        return {"ok": ok_cnt, "fail": fail_cnt, "skip": skip_cnt, "mutex_conflicts": mutex_conflicts}

    def analyze(self) -> dict[str, Any]:
        """Compute full fill rates, pipe checks, voltage drop, BFS topology audit & KPIs."""
        nodes_g, adj, eq_vmap, rv_lim = self._build_graph()
        cables = self.data["cables"]
        issues: list[dict[str, str]] = []

        # 1. Voltage drop & cable health (evaluate top floor when standard-floor array is active)
        k_wave = float(self.data.get("settings", {}).get("k_wave", self.data.get("k_wave", 1.025)))
        zone_mult: dict[str, int] = {}
        for nd in self.data.get("nodes", []):
            if (nd.get("ntype") or "").upper() == "RISER":
                zn = (nd.get("zone") or "").strip().upper()
                rc = max(1, int(nd.get("repcnt", 1) or 1))
                if zn and rc > 1:
                    zone_mult[zn] = max(zone_mult.get(zn, 1), rc)

        eq_name_map = {
            str(eq.get("tag") or "").strip().upper(): str(eq.get("name") or "").strip()
            for eq in self.data.get("equipment", [])
        }
        for c in cables:
            c["from_name"] = eq_name_map.get(str(c.get("from") or "").strip().upper(), "")
            c["to_name"] = eq_name_map.get(str(c.get("to") or "").strip().upper(), "")
            kw = float(c.get("kw") or 0.0)
            rc = max(1, int(c.get("repcnt", 1) or 1))
            rstep = float(c.get("repstep", 0.0) or 0.0)
            rfeed = (c.get("feed") or "RADIAL").strip().upper()
            l_eval = float(c.get("l_single", 0.0))
            if rc > 1 and rfeed == "RADIAL":
                l_eval = l_eval + k_wave * rstep * (rc - 1)
            vd = calc_voltage_drop_pct(
                c.get("spec", ""), c.get("sys", "P"), l_eval, int(c.get("cnt", 1)), kw,
                pf=float(c.get("pf") or 0.85), volt=float(c.get("volt") or 0.0) or None,
            )
            c["vdrop_pct"] = vd
            if vd is not None and vd > 5.0:
                issues.append({
                    "severity": "ERROR", "category": "电压降超限", "target": c.get("cid", ""),
                    "message": f"真实路径长 {c.get('l_single')}m，负荷 {kw}kW，计算压降 ΔU={vd:.2f}% > 5.0% 规范限值",
                    "advice": "建议加大电缆截面一档或增设并联根数后重新敷设。",
                })
            elif vd is not None and vd > 3.5:
                issues.append({
                    "severity": "WARN", "category": "电压降偏高", "target": c.get("cid", ""),
                    "message": f"真实路径长 {c.get('l_single')}m，负荷 {kw}kW，计算压降 ΔU={vd:.2f}% (接近 5% 限值)",
                    "advice": "建议核对配电系统总压降分配。",
                })
            if c.get("mutex_conflict"):
                issues.append({
                    "severity": "ERROR", "category": "双电源互斥冲突", "target": c.get("cid", ""),
                    "message": f"互斥组 [{c.get('mutex')}] 未找到完全独立的备用路由，被迫与主回路共用桥架/管道",
                    "advice": "请按规范增设独立防火桥架或独立埋管通道后重新执行批量寻路。",
                })
            if c.get("route_error"):
                issues.append({
                    "severity": "ERROR", "category": "电缆无法连通", "target": c.get("cid", ""),
                    "message": c["route_error"],
                    "advice": "请检查起止设备距离及中间桥架/电缆井/埋管连通性。",
                })

        # 2. Tray fill rates (multiply radial standard-floor cables by N on non-standard-floor upstream trays)
        trays_out = []
        over_trays = 0
        for t in self.data["trays"]:
            tid = t.get("id", "")
            sys_ = (t.get("sys") or "P").upper()
            tzone = (t.get("zone") or "1F").strip().upper()
            w, h = float(t.get("w", 300)), float(t.get("h", 150))
            cap = max(1.0, w * h)
            used = 0.0
            ccnt = 0
            for c in cables:
                rids = [x.strip() for x in (c.get("rids") or "").split(",") if x.strip()]
                if tid in rids:
                    n_c = max(1, int(c.get("cnt", 1)))
                    rc = max(1, int(c.get("repcnt", 1) or 1))
                    rfeed = (c.get("feed") or "RADIAL").strip().upper()
                    cz = (c.get("stdzone") or "").strip().upper()
                    mult = rc if (rc > 1 and rfeed == "RADIAL" and tzone != cz) else 1
                    od = float(c.get("od", 20.0))
                    used += (n_c * mult) * 0.785398 * od * od
                    ccnt += n_c * mult
            pct = 100.0 * used / cap
            lim = 50.0 if sys_ == "C" else 40.0
            status = "OVER" if pct > lim else ("WARN" if pct >= 0.75 * lim else "OK")
            rec_w, rec_h, rec_pct = recommend_tray_size(used, sys_, w, h) if status == "OVER" else (int(w), int(h), pct)
            zm = zone_mult.get(tzone, 1)
            row = dict(t)
            row.update({
                "cable_cnt": ccnt, "fill_pct": round(pct, 2), "fill_lim": lim,
                "status": status, "rec_w": int(rec_w), "rec_h": int(rec_h), "rec_pct": round(rec_pct, 1),
                "zone_mult": zm, "total_len_m": round(float(t.get("len_m", 0.0)) * zm, 2),
            })
            trays_out.append(row)
            if status == "OVER":
                over_trays += 1
                issues.append({
                    "severity": "ERROR", "category": "桥架填充率超载", "target": tid,
                    "message": f"{int(w)}x{int(h)} 桥架穿缆 {ccnt} 根，填充率 {pct:.1f}% > 限值 {lim:.0f}%",
                    "advice": f"建议一键扩容为 {int(rec_w)}x{int(rec_h)} (扩容后填充率 {rec_pct:.1f}%)。",
                })

        # 3. Trench cable counts
        trenches_out = []
        for tr in self.data["trenches"]:
            gid = tr.get("id", "")
            tr_zone = (tr.get("zone") or "OUT").strip().upper()
            zm = zone_mult.get(tr_zone, 1)
            ccnt = sum(max(1, int(c.get("cnt", 1))) for c in cables if gid in [x.strip() for x in (c.get("rids") or "").split(",")])
            row = dict(tr)
            row["cable_cnt"] = ccnt
            row["zone_mult"] = zm
            row["total_len_m"] = round(float(tr.get("len_m", 0.0)) * zm, 2)
            trenches_out.append(row)

        # 4. Pipe fill rates, GB 50217 1-cable-per-duct hole check, 1.5D & bend limits
        pipes_out = []
        over_pipes = 0
        for p in self.data["pipes"]:
            pid = p.get("id", "")
            pzone = (p.get("zone") or "1F").strip().upper()
            dn = float(p.get("dn", 50))
            pcnt = max(1, int(p.get("cnt", 1)))
            din = DN_INNER.get(int(dn), dn * 0.92)
            one_area = max(1.0, 0.785398 * din * din)
            area = pcnt * one_area
            used = 0.0
            ccnt = 0
            max_od = 0.0
            pwr_holes = 0
            ctl_area = 0.0
            for c in cables:
                rids = [x.strip() for x in (c.get("rids") or "").split(",") if x.strip()]
                if pid in rids:
                    n_c = max(1, int(c.get("cnt", 1)))
                    rc = max(1, int(c.get("repcnt", 1) or 1))
                    rfeed = (c.get("feed") or "RADIAL").strip().upper()
                    cz = (c.get("stdzone") or "").strip().upper()
                    mult = rc if (rc > 1 and rfeed == "RADIAL" and pzone != cz) else 1
                    od = float(c.get("od", 20.0))
                    csys = (c.get("sys") or "P").strip().upper()
                    used += (n_c * mult) * 0.785398 * od * od
                    ccnt += n_c * mult
                    max_od = max(max_od, od)
                    if csys == "C":
                        ctl_area += (n_c * mult) * 0.785398 * od * od
                    else:
                        pwr_holes += n_c * mult
            ctl_holes = max(1, math.ceil(ctl_area / (0.40 * one_area))) if ctl_area > 0 else 0
            used_holes = pwr_holes + ctl_holes
            spare_holes = pcnt - used_holes
            pct_1 = (100.0 * 0.785398 * max_od * max_od / one_area) if pwr_holes > 0 else 0.0
            pct = max(100.0 * used / area, pct_1)
            pts = [(float(pt[0]), float(pt[1])) for pt in (p.get("pts") or [])]
            bends = int(p.get("bends")) if p.get("bends") is not None else poly_bend_count(pts)
            len_m = float(p.get("len_m", 0.0))
            max_len = pipe_max_len_by_bends(bends)
            if spare_holes < 0:
                status = "OVER_CNT"
            elif ccnt > 0 and din < 1.5 * max_od:
                status = "OVER_DIA"
            elif pct > 40.0:
                status = "OVER_FILL"
            elif len_m > max_len:
                status = "OVER_BEND"
            elif pct >= 30.0 or (used_holes > 0 and spare_holes == 0):
                status = "WARN"
            else:
                status = "OK"
            rec_cnt = (used_holes + 1) if spare_holes < 0 else pcnt
            rec_dn, rec_pct = recommend_pipe_dn(used, max_od, max(pcnt, rec_cnt), dn) if status in ("OVER_CNT", "OVER_FILL", "OVER_DIA") else (int(dn), pct)
            zm = zone_mult.get(pzone, 1)
            row = dict(p)
            row.update({
                "cable_cnt": ccnt, "used_holes": used_holes, "spare_holes": spare_holes,
                "rec_cnt": int(rec_cnt), "fill_pct": round(pct, 2), "max_od": round(max_od, 1),
                "din": round(din, 1), "bends": bends, "max_len": max_len,
                "status": status, "rec_dn": int(rec_dn), "rec_pct": round(rec_pct, 1),
                "zone_mult": zm,
            })
            pipes_out.append(row)
            if status == "OVER_CNT":
                over_pipes += 1
                issues.append({
                    "severity": "ERROR", "category": "埋管管孔不足", "target": pid,
                    "message": f"{pcnt}×DN{int(dn)} 埋管共 {pcnt} 孔，电力一孔一缆已占 {used_holes} 孔，缺少 {-spare_holes} 孔",
                    "advice": f"按 N+1 预留 1 孔建议扩容为 {int(rec_cnt)}×DN{int(rec_dn)}。",
                })
            elif status in ("OVER_FILL", "OVER_DIA"):
                over_pipes += 1
                msg = f"穿管率 {pct:.1f}% > 40%" if status == "OVER_FILL" else f"管内径 {din:.0f}mm < 1.5×电缆外径({max_od:.1f}mm)"
                issues.append({
                    "severity": "ERROR", "category": "埋管管径不足", "target": pid,
                    "message": f"DN{int(dn)} {msg}",
                    "advice": f"建议一键反推升档为 DN{int(rec_dn)}。",
                })
            elif status == "OVER_BEND":
                issues.append({
                    "severity": "WARN", "category": "埋管弯头/管长超限", "target": pid,
                    "message": f"含 {bends} 个弯头，单段长 {len_m:.1f}m > GB 50217 限值 {max_len:.0f}m",
                    "advice": "建议在管段中点使用 QJNODE 增设过线盒 (JB) 或手孔井。",
                })

        # 4b. Vertical Riser Shaft Tray Sizing & BOM
        riser_groups: dict[str, dict[str, Any]] = {}
        for nd in self.data.get("nodes", []):
            if (nd.get("ntype") or "").upper() != "RISER":
                continue
            p = (nd.get("portal") or "").strip()
            pk = p.upper()
            if not pk:
                continue
            el1 = float(nd.get("el1", 0.0) or 0.0)
            step = float(nd.get("step", 3.0) or 3.0)
            rc = max(1, int(nd.get("repcnt", 1) or 1))
            feed = (nd.get("feed") or "RADIAL").strip().upper()
            sys_ = (nd.get("sys") or "ALL").strip().upper()
            vtw = float(nd.get("vtw", 0.0) or 0.0)
            vth = float(nd.get("vth", 0.0) or 0.0)
            vlen = float(nd.get("vlen", 0.0) or 0.0)
            top_el = el1 + max(0, rc - 1) * step
            g = riser_groups.get(pk)
            if g is None:
                riser_groups[pk] = {
                    "portal": p, "sys": sys_, "vtw": vtw, "vth": vth, "vlen": vlen,
                    "min_el": el1, "max_el": top_el, "repcnt": rc, "feed": feed,
                    "zone": (nd.get("zone") or "1F").strip(),
                }
            else:
                if g["sys"] == "ALL" and sys_ != "ALL":
                    g["sys"] = sys_
                g["vtw"] = max(g["vtw"], vtw)
                g["vth"] = max(g["vth"], vth)
                g["vlen"] = max(g["vlen"], vlen)
                g["min_el"] = min(g["min_el"], el1)
                g["max_el"] = max(g["max_el"], top_el)
                if rc > g["repcnt"]:
                    g["repcnt"] = rc
                    g["feed"] = feed
                    g["zone"] = (nd.get("zone") or g["zone"]).strip()

        risers_out = []
        for pk, g in riser_groups.items():
            vtw, vth = g["vtw"], g["vth"]
            if vtw <= 0 or vth <= 0:
                continue
            vlen = g["vlen"] if g["vlen"] > 0 else max(0.0, g["max_el"] - g["min_el"])
            used = 0.0
            ccnt = 0
            for c in cables:
                rids_u = [x.strip().upper() for x in (c.get("rids") or "").split(",") if x.strip()]
                if pk in rids_u:
                    n_c = max(1, int(c.get("cnt", 1)))
                    mult = g["repcnt"] if (g["repcnt"] > 1 and g["feed"] == "RADIAL") else 1
                    od = float(c.get("od", 20.0))
                    used += (n_c * mult) * 0.785398 * od * od
                    ccnt += n_c * mult
            cap = max(1.0, vtw * vth)
            pct = 100.0 * used / cap
            lim = 50.0 if g["sys"] == "C" else 40.0
            status = "OVER" if pct > lim else ("WARN" if pct >= 0.75 * lim else "OK")
            rec_w, rec_h, rec_pct = recommend_tray_size(used, g["sys"], vtw, vth) if status == "OVER" else (int(vtw), int(vth), pct)
            risers_out.append({
                "portal": g["portal"], "sys": g["sys"], "w": int(vtw), "h": int(vth),
                "len_m": round(vlen, 2), "min_el": round(g["min_el"], 2), "max_el": round(g["max_el"], 2),
                "repcnt": g["repcnt"], "feed": g["feed"], "zone": g["zone"],
                "cable_cnt": ccnt, "fill_pct": round(pct, 2), "fill_lim": lim,
                "status": status, "rec_w": int(rec_w), "rec_h": int(rec_h), "rec_pct": round(rec_pct, 1),
            })
            if status == "OVER":
                over_trays += 1
                issues.append({
                    "severity": "ERROR", "category": "竖井竖向桥架超载", "target": g["portal"],
                    "message": f"竖井 {g['portal']} ({int(vtw)}x{int(vth)}, 高 {vlen:.2f}m) 穿缆 {ccnt} 根，填充率 {pct:.1f}% > {lim:.0f}%",
                    "advice": f"建议将竖向桥架扩容至 {int(rec_w)}x{int(rec_h)} (扩容后 {rec_pct:.1f}%)。",
                })

        # 5. Topology BFS audit (isolated EQs, disconnected subnets, unpaired risers, duplicate tags)
        seen_tags = set()
        att_eqs = []
        for eq in self.data["equipment"]:
            tag = (eq.get("tag") or "").strip().upper()
            if tag in seen_tags:
                issues.append({
                    "severity": "ERROR", "category": "设备重号", "target": tag,
                    "message": f"图纸中存在重复设备位号 {tag}",
                    "advice": "请修改其中一台设备的位号，防止电缆起终点误绑定。",
                })
            seen_tags.add(tag)
            v_info = eq_vmap.get(tag)
            if not v_info or not adj.get(v_info[0]):
                issues.append({
                    "severity": "ERROR", "category": "孤岛设备", "target": tag,
                    "message": f"设备 {tag} 未在自动上桥阈值内找到可用桥架/电缆沟/电缆井/埋管",
                    "advice": "请就近补画埋管/桥架或适当增大 QJSET 自动上桥净距阈值。",
                })
            else:
                att_eqs.append((tag, v_info[0]))

        # BFS connected components (no EQ tunneling)
        visited_eq = set()
        comps = []
        for tag, vid in att_eqs:
            if vid in visited_eq:
                continue
            q = [vid]
            seen_v = {vid}
            while q:
                cur = q.pop(0)
                for ed in adj.get(cur, []):
                    nv = ed["to"]
                    if nv not in seen_v:
                        seen_v.add(nv)
                        if nv < rv_lim:
                            q.append(nv)
            ctags = [t for t, v in att_eqs if v in seen_v]
            for _, v in att_eqs:
                if v in seen_v:
                    visited_eq.add(v)
            comps.append(ctags)

        if len(comps) > 1:
            issues.append({
                "severity": "ERROR", "category": "物理路由断连", "target": f"{len(comps)}个子网",
                "message": " | ".join(f"子网#{i+1}: {','.join(ct)}" for i, ct in enumerate(comps)),
                "advice": "请在 CAD 中运行 QJCHECK 查看红圈定位断口，并补齐桥架/埋管/电缆井衔接。",
            })

        # Unpaired risers
        portals: dict[str, int] = {}
        for nd in self.data["nodes"]:
            if (nd.get("ntype") or "").upper() == "RISER":
                pk = (nd.get("portal") or "").upper()
                if pk:
                    portals[pk] = portals.get(pk, 0) + 1
        for pk, cnt_p in portals.items():
            if cnt_p < 2:
                issues.append({
                    "severity": "WARN", "category": "单端竖井", "target": pk,
                    "message": f"跨层竖井传送门 [{pk}] 仅有 1 处，缺少配对楼层竖井",
                    "advice": "请在目标楼层对应位置放置相同配对键的 QJNODE 竖井。",
                })

        total_cable_m = round(sum(float(c.get("l_total", 0.0)) for c in cables), 1)
        return {
            "dwg_base": self.data.get("dwg_base", "QJRouteMac"),
            "dwg_dir": self.data.get("dwg_dir", "/tmp/"),
            "k_wave": float(self.data["settings"]["k_wave"]),
            "settings": self.data["settings"],
            "cables": cables,
            "trays": trays_out,
            "riser_trays": risers_out,
            "trenches": trenches_out,
            "pipes": pipes_out,
            "wells": self.data["wells"],
            "equipment": self.data["equipment"],
            "issues": issues,
            "kpi": {
                "cable_count": len(cables),
                "total_cable_m": total_cable_m,
                "tray_count": len(trays_out),
                "trench_count": len(trenches_out),
                "well_count": len(self.data["wells"]),
                "pipe_count": len(pipes_out),
                "eq_count": len(self.data["equipment"]),
                "over_trays": over_trays,
                "over_pipes": over_pipes,
                "error_count": sum(1 for x in issues if x["severity"] == "ERROR"),
                "warn_count": sum(1 for x in issues if x["severity"] == "WARN"),
            },
        }

    def apply_auto_upgrades(self) -> dict[str, int]:
        """Upgrade all overloaded trays & pipes in memory to recommended GB sizes."""
        rep = self.analyze()
        up_t = 0
        up_p = 0
        t_rec = {t["id"]: (t["rec_w"], t["rec_h"]) for t in rep["trays"] if t["status"] == "OVER"}
        for t in self.data["trays"]:
            if t["id"] in t_rec:
                rw, rh = t_rec[t["id"]]
                if rw > float(t.get("w", 0)) or rh > float(t.get("h", 0)):
                    t["w"], t["h"] = rw, rh
                    t["_upgraded"] = True
                    up_t += 1
        p_rec = {p["id"]: (p["rec_dn"], p.get("rec_cnt", p.get("cnt", 1))) for p in rep["pipes"] if p["status"] in ("OVER_CNT", "OVER_FILL", "OVER_DIA")}
        for p in self.data["pipes"]:
            if p["id"] in p_rec:
                rdn, rcnt = p_rec[p["id"]]
                changed = False
                if rdn > float(p.get("dn", 0)):
                    p["dn"] = rdn
                    changed = True
                if rcnt > int(p.get("cnt", 1)):
                    p["cnt"] = rcnt
                    changed = True
                if changed:
                    p["_upgraded"] = True
                    up_p += 1
        return {"upgraded_trays": up_t, "upgraded_pipes": up_p}

    def import_csv_text(self, csv_text: str) -> dict[str, int]:
        """Import standard QJ CSV or LVSingleLine.lsp 14+ column CSV."""
        reader = csv.reader(io.StringIO(csv_text.lstrip("\ufeff")))
        rows = [r for r in reader if any(c.strip() for c in r)]
        if len(rows) < 2:
            return {"imported": 0, "updated": 0}
        header = rows[0]
        is_lv = len(header) >= 14
        existing = {c["cid"].upper(): c for c in self.data["cables"]}
        imported = updated = 0

        for idx, cols in enumerate(rows[1:], 1):
            if is_lv:
                ftag = cols[0].strip() if len(cols) > 0 else ""
                ttag = (cols[5].strip() if len(cols) > 5 and cols[5].strip() else (cols[4].strip() if len(cols) > 4 else ""))
                cid = cols[1].strip() if len(cols) > 1 and cols[1].strip() else f"WP{idx:02d}"
                spec = cols[11].strip() if len(cols) > 11 else "ZC-YJV-0.6/1kV-4x25"
                kw = float(cols[6]) if len(cols) > 6 and re.match(r"^\d+(\.\d+)?$", cols[6].strip()) else 0.0
                sys_ = "E" if any(k in (cid + spec).upper() for k in ("WE", "NH", "WDZN", "APE")) else "P"
                cnt = 1
                _, _, od, _ = parse_spec_metrics(spec)
                mtx = ""
            else:
                if len(cols) < 5:
                    continue
                cid = cols[0].strip()
                ftag = cols[1].strip()
                ttag = cols[2].strip()
                sys_ = (cols[3].strip() or "P").upper()
                spec = cols[4].strip()
                cnt = int(cols[5].strip()) if len(cols) > 5 and cols[5].strip().isdigit() else 1
                _, _, est_od, _ = parse_spec_metrics(spec)
                od = float(cols[6].strip()) if len(cols) > 6 and re.match(r"^\d+(\.\d+)?$", cols[6].strip()) else est_od
                mtx = cols[7].strip() if len(cols) > 7 else ""
                kw = float(cols[8].strip()) if len(cols) > 8 and re.match(r"^\d+(\.\d+)?$", cols[8].strip()) else 0.0

            if not (cid and ftag and ttag):
                continue
            item = {
                "cid": cid, "from": ftag, "to": ttag, "sys": sys_, "spec": spec,
                "cnt": cnt, "od": od, "mutex": mtx, "kw": kw, "locked": False,
                "l_tray": 0.0, "l_trench": 0.0, "l_pipe": 0.0, "l_vert": 0.0,
                "l_drop": 0.0, "l_term": 0.0, "l_well": 0.0, "l_single": 0.0, "l_total": 0.0,
                "rids": "", "path": "",
            }
            if cid.upper() in existing:
                existing[cid.upper()].update(item)
                updated += 1
            else:
                self.data["cables"].append(item)
                existing[cid.upper()] = item
                imported += 1
        return {"imported": imported, "updated": updated}

    def export_cad_sync_csv(self, out_path: str) -> str:
        """Write pure ASCII-safe directive CSV for AutoCAD's QJSYNC command."""
        lines = ["# QJRouteMac v1.2 CAD Sync Directives (Run QJSYNC in AutoCAD for Mac)"]
        for t in self.data["trays"]:
            if t.get("_upgraded"):
                lines.append(f"UPGRADE_TRAY,{t['id']},{int(float(t['w']))},{int(float(t['h']))}")
        for p in self.data["pipes"]:
            if p.get("_upgraded"):
                lines.append(f"UPGRADE_PIPE,{p['id']},{int(float(p['dn']))},{int(p.get('cnt', 1))}")
        for c in self.data["cables"]:
            lk = "1" if c.get("locked") else "0"
            spec_clean = str(c.get("spec", "")).replace(",", " ")
            lines.append(
                f"CABLE,{c.get('cid','')},{c.get('from','')},{c.get('to','')},"
                f"{c.get('sys','P')},{spec_clean},{int(c.get('cnt',1))},{float(c.get('od',20.0)):.1f},{lk}"
            )
        with open(out_path, "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
        return out_path


def merge_snapshots(snapshots: list[dict[str, Any]], project_name: str = "多图纸合并汇总") -> dict[str, Any]:
    """Merge multiple QJRouteSnapshot JSON dicts across DWGs with collision-safe ID scoping."""
    valid_snaps = [s for s in snapshots if isinstance(s, dict)]
    if not valid_snaps:
        raise ValueError("至少需要 1 份有效的图纸快照 JSON")

    # Count occurrences of route IDs, equipment tags, and cable IDs across DWGs
    rid_occ: dict[str, int] = {}
    eq_occ: dict[str, int] = {}
    cid_occ: dict[str, int] = {}
    for sn in valid_snaps:
        seen_r: set[str] = set()
        for key in ("trays", "trenches", "pipes", "wells"):
            for item in sn.get(key) or []:
                rid = str(item.get("id") or "").strip().upper()
                if rid and rid not in seen_r:
                    seen_r.add(rid)
                    rid_occ[rid] = rid_occ.get(rid, 0) + 1
        seen_e: set[str] = set()
        for eq in sn.get("equipment") or []:
            tag = str(eq.get("tag") or "").strip().upper()
            if tag and tag not in seen_e:
                seen_e.add(tag)
                eq_occ[tag] = eq_occ.get(tag, 0) + 1
        seen_c: set[str] = set()
        for c in sn.get("cables") or []:
            cid = str(c.get("cid") or "").strip().upper()
            if cid and cid not in seen_c:
                seen_c.add(cid)
                cid_occ[cid] = cid_occ.get(cid, 0) + 1

    first = valid_snaps[0]
    merged: dict[str, Any] = {
        "schema_version": first.get("schema_version", "1.2"),
        "plugin_version": first.get("plugin_version", "1.3.0-Mac"),
        "dwg_dir": next((s.get("dwg_dir") for s in valid_snaps if s.get("dwg_dir")), "/tmp/"),
        "dwg_base": project_name or "多图纸合并汇总",
        "unit": first.get("unit", "mm"),
        "k_wave": float(first.get("k_wave", 1.025)),
        "settings": dict(first.get("settings") or {}),
        "source_dwgs": [],
        "trays": [], "trenches": [], "pipes": [], "wells": [],
        "equipment": [], "nodes": [], "cables": [],
    }

    used_prefixes: set[str] = set()
    for idx, sn in enumerate(valid_snaps, 1):
        base = str(sn.get("dwg_base") or f"DWG{idx}").strip()
        prefix = base
        if prefix in used_prefixes:
            prefix = f"{base}#{idx}"
        used_prefixes.add(prefix)
        merged["source_dwgs"].append(base)

        rid_map: dict[str, str] = {}
        for key in ("trays", "trenches", "pipes", "wells"):
            for item in sn.get(key) or []:
                row = dict(item)
                rid = str(row.get("id") or "").strip()
                if rid and rid_occ.get(rid.upper(), 0) > 1:
                    new_rid = f"{prefix}:{rid}"
                    rid_map[rid.upper()] = new_rid
                    row["id"] = new_rid
                row["source_dwg"] = base
                merged[key].append(row)

        eq_map: dict[str, str] = {}
        for eq in sn.get("equipment") or []:
            row = dict(eq)
            tag = str(row.get("tag") or "").strip()
            if tag and eq_occ.get(tag.upper(), 0) > 1:
                new_tag = f"{prefix}:{tag}"
                eq_map[tag.upper()] = new_tag
                row["tag"] = new_tag
            row["source_dwg"] = base
            merged["equipment"].append(row)

        for nd in sn.get("nodes") or []:
            row = dict(nd)
            nid = str(row.get("id") or "").strip()
            if nid and len(valid_snaps) > 1:
                row["id"] = f"{prefix}:{nid}"
            row["source_dwg"] = base
            merged["nodes"].append(row)

        for c in sn.get("cables") or []:
            row = dict(c)
            cid = str(row.get("cid") or "").strip()
            if cid and cid_occ.get(cid.upper(), 0) > 1:
                row["cid"] = f"{prefix}:{cid}"
            ftag = str(row.get("from") or "").strip()
            ttag = str(row.get("to") or "").strip()
            if ftag.upper() in eq_map:
                row["from"] = eq_map[ftag.upper()]
            if ttag.upper() in eq_map:
                row["to"] = eq_map[ttag.upper()]
            raw_rids = [x.strip() for x in str(row.get("rids") or "").split(",") if x.strip()]
            mapped_rids = [rid_map.get(r.upper(), r) for r in raw_rids]
            row["rids"] = ",".join(mapped_rids)
            row["source_dwg"] = base
            merged["cables"].append(row)

    return merged
