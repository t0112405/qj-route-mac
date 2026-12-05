#!/usr/bin/env python3
"""
Regression test suite for QJRouteMac v1.2.6-Mac:
  1. Companion Workbench AutoCAD \\U+XXXX JSON escape sanitizer & /api/reload + /api/version
  2. All DCL toggles & popup_lists have action_tile state tracking; QJEDIT respects AUTOLAB
  3. QJTRACE multi-cable/multi-EQ/multi-tray selection & multi-color highlight
  4. Cross-entity angled corner closure + identical-spec auto-merge in QJTRAY/QJTRENCH
  5. QJUPGRADE smart local segmented load-profiling & auto-split
  6. Standard-floor RISER array (RADIAL/TRUNK, ZONE multiplier) + Vertical Riser Tray sizing & Excel BOM
"""

import json
import os
import re
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "companion"))

from qj_panel import sanitize_acad_json_text, load_json_with_acad_sanitize, decode_acad_unicode, PanelState
from qj_engine import QJProjectEngine
from qj_xlsx import export_excel_report

LSP_PATH = os.path.join(ROOT, "QJRouteMac.lsp")
DCL_PATH = os.path.join(ROOT, "QJRouteMac.dcl")


def read_text(p: str) -> str:
    with open(p, "r", encoding="utf-8") as f:
        return f.read()


def test_acad_unicode_json_sanitizer() -> None:
    raw = '{\n  "dwg_dir": "/Volumes/\\U+5DE5\\U+4F5C/test/",\n  "dwg_base": "Drawing1"\n}'
    sanitized = sanitize_acad_json_text(raw)
    data = json.loads(sanitized)
    assert data["dwg_dir"] == "/Volumes/工作/test/", f"unexpected dwg_dir: {data['dwg_dir']}"

    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as tf:
        tf.write(raw)
        tpath = tf.name
    try:
        parsed = load_json_with_acad_sanitize(tpath)
        assert parsed["dwg_dir"] == "/Volumes/工作/test/"
        st = PanelState(tpath)
        assert not st.is_demo
        assert st.payload()["dwg_dir"] == "/Volumes/工作/test/"
    finally:
        os.remove(tpath)
    print("  [PASS] AutoCAD \\U+XXXX JSON escape sanitizer & PanelState load")


def test_dcl_and_lsp_v126_contracts() -> None:
    lsp = read_text(LSP_PATH)
    dcl = read_text(DCL_PATH)

    # 1. Pure classic AutoLISP: zero vl-/vla-/vlax-/vlr- in code
    code_only = "\n".join(line.split(";", 1)[0] for line in lsp.splitlines())
    assert not re.search(r"\bvl[arx]?-", code_only, re.IGNORECASE), "Found forbidden vl-*/vla-*/vlax-*/vlr-* symbol!"

    # 2. Every DCL toggle key has an action_tile tracker in LISP
    for tg in ("tg_label", "tg_via", "tg_trace", "tg_mask", "tg_strict", "tg_ortho_drop", "tg_exp_json"):
        assert f'action_tile "{tg}"' in lsp, f"Missing action_tile for toggle {tg}"

    # 3. QJTRACE multi-cable & QJEDIT AUTOLAB respect
    assert "(defun qj:highlight-cables" in lsp
    assert "(qj:delete-ent-labels e)" in lsp

    # 4. Auto-merge & cross-entity corner closure
    assert "(defun qj:try-auto-merge-corridor" in lsp
    assert "(qj:try-auto-merge-corridor ent \"TRAY\")" in lsp
    assert "(qj:try-auto-merge-corridor ent \"TRENCH\")" in lsp

    # 5. Local segmented upgrade
    assert "(defun qj:do-auto-upgrade-ex" in lsp
    assert "Local Whole" in lsp

    # 6. Standard-floor RISER array & vertical tray DCL + LISP
    for key in ("ed_rep_cnt", "pop_feed", "pop_vtray", "ed_vtw", "ed_vth", "ed_vlen"):
        assert f'key = "{key}"' in dcl, f"Missing DCL key {key}"
    assert "(defun qj:calc-riser-fills" in lsp
    assert "(defun qj:calc-zone-mult-map" in lsp
    print("  [PASS] DCL & AutoLISP v1.2.6 contracts & pure classic AutoLISP check")


def test_standard_floor_array_and_vertical_tray_engine() -> None:
    # 30-floor building: 1F switchgear -> R-1# riser -> 3F standard floor (every 3 floors = 10 repeats, step 9.0m)
    snap_radial = {
        "dwg_base": "HighRise_30F",
        "dwg_dir": "/tmp/",
        "k_wave": 1.025,
        "settings": {
            "snap_tol": 150.0, "attach_tol": 3000.0, "el_tol": 0.05,
            "strict_sys": True, "k_wave": 1.025, "round_mode": "0.1",
            "term_head": 0.0, "pipe_weight": 1.15, "trench_wt": 1.02, "drop_weight": 1.30,
        },
        "trays": [
            {"id": "T-1F", "sys": "P", "ttype": "CT", "w": 200, "h": 100, "el1": 3.6, "el2": 3.6, "len_m": 10.0, "zone": "1F", "pts": [[0, 0], [10000, 0]]},
            {"id": "T-3F", "sys": "P", "ttype": "CT", "w": 200, "h": 100, "el1": 9.6, "el2": 9.6, "len_m": 12.0, "zone": "3F", "pts": [[50000, 0], [62000, 0]]},
        ],
        "trenches": [],
        "wells": [],
        "pipes": [],
        "nodes": [
            {"id": "N-001", "ntype": "RISER", "portal": "R-1#", "sys": "ALL", "el1": 3.6, "el2": 3.6, "step": 9.0, "repcnt": 1, "feed": "RADIAL", "vtw": 300, "vth": 150, "vlen": 0.0, "extra": 0.0, "x": 10000, "y": 0, "zone": "1F"},
            {"id": "N-002", "ntype": "RISER", "portal": "R-1#", "sys": "ALL", "el1": 9.6, "el2": 9.6, "step": 9.0, "repcnt": 10, "feed": "RADIAL", "vtw": 300, "vth": 150, "vlen": 0.0, "extra": 0.0, "x": 50000, "y": 0, "zone": "3F"},
        ],
        "equipment": [
            {"tag": "AA-01", "eqtype": "AA", "el": 0.0, "reserve": 2.0, "w": 800, "d": 600, "x": 0, "y": 0, "zone": "1F"},
            {"tag": "AP-STD", "eqtype": "AP", "el": 1.5, "reserve": 1.5, "w": 550, "d": 350, "x": 62000, "y": 0, "zone": "3F"},
        ],
        "cables": [
            {"cid": "WP01", "from": "AA-01", "to": "AP-STD", "sys": "P", "spec": "ZC-YJV-0.6/1kV-4x50+1x25", "cnt": 1, "od": 33.0, "kw": 50.0},
        ],
    }

    eng = QJProjectEngine(snap_radial)
    r = eng.route_all_cables()
    assert r["ok"] == 1 and r["fail"] == 0, f"routing failed: {r}"
    rep = eng.analyze()

    cab = rep["cables"][0]
    assert cab["repcnt"] == 10
    assert cab["feed"] == "RADIAL"
    l1 = cab["l_single"]
    expected_total = round(10 * l1 + 1.025 * 9.0 * 45, 2)
    assert abs(cab["l_total"] - expected_total) < 0.2, f"expected ~{expected_total}, got {cab['l_total']}"

    # 1F upstream tray carries 10 cables; 3F standard-floor tray carries 1 cable & has zone_mult=10
    t_map = {t["id"]: t for t in rep["trays"]}
    assert t_map["T-1F"]["cable_cnt"] == 10, f"T-1F should carry 10 cables, got {t_map['T-1F']['cable_cnt']}"
    assert t_map["T-3F"]["cable_cnt"] == 1, f"T-3F should carry 1 cable, got {t_map['T-3F']['cable_cnt']}"
    assert t_map["T-3F"]["zone_mult"] == 10
    assert t_map["T-3F"]["total_len_m"] == 120.0

    # Vertical riser tray R-1#: el 3.6 -> 9.6 + 9*9 = 90.6 => len_m = 87.0m, 10 cables
    assert len(rep["riser_trays"]) == 1
    rt = rep["riser_trays"][0]
    assert rt["portal"] == "R-1#"
    assert abs(rt["len_m"] - 87.0) < 0.01, f"expected 87.0m vertical tray, got {rt['len_m']}"
    assert rt["cable_cnt"] == 10

    # Export Excel to verify no runtime errors with riser_trays & zone_mult
    with tempfile.NamedTemporaryFile(suffix=".xlsx", delete=False) as xf:
        xpath = xf.name
    try:
        export_excel_report(rep, xpath)
        assert os.path.getsize(xpath) > 3000
    finally:
        os.remove(xpath)

    print("  [PASS] 30F standard-floor RADIAL array, ZONE multiplier, vertical riser tray & Excel export")


if __name__ == "__main__":
    print("Running QJRouteMac v1.2.6 regression tests...")
    test_acad_unicode_json_sanitizer()
    test_dcl_and_lsp_v126_contracts()
    test_standard_floor_array_and_vertical_tray_engine()
    print("ALL v1.2.6 TESTS PASSED!")
