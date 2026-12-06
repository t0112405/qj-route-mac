#!/usr/bin/env python3
"""
Regression test suite for QJRouteMac Phase 4:
  1. Pure classic AutoLISP + balanced parens
  2. QJSECT true-scale tray cross-section detail drawing
  3. QJPLOTROUTE splayed parallel cable routing diagram + QJCLEAN support
  4. Cross-DWG merge_snapshots() + QJProjectEngine analysis + Excel export + Workbench API/UI
"""

import os
import re
import sys
import tempfile
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "companion"))

from qj_engine import QJProjectEngine, merge_snapshots
from qj_xlsx import export_excel_report

LSP_PATH = os.path.join(ROOT, "QJRouteMac.lsp")
PANEL_PATH = os.path.join(ROOT, "companion", "qj_panel.py")
HTML_PATH = os.path.join(ROOT, "companion", "index.html")


def read_text(p: str) -> str:
    with open(p, "r", encoding="utf-8") as f:
        return f.read()


def check_lisp_parens(src: str) -> int:
    depth = 0
    in_str = False
    esc = False
    in_comment = False
    for ch in src:
        if in_comment:
            if ch in ("\n", "\r"):
                in_comment = False
            continue
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == ";":
            in_comment = True
        elif ch == '"':
            in_str = True
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            assert depth >= 0, "Unexpected closing parenthesis!"
    return depth


def test_phase4_lsp_and_ui_contracts() -> None:
    lsp = read_text(LSP_PATH)
    panel = read_text(PANEL_PATH)
    html = read_text(HTML_PATH)

    code_only = "\n".join(line.split(";", 1)[0] for line in lsp.splitlines())
    assert not re.search(r"\bvl[arx]?-", code_only, re.IGNORECASE), "Found forbidden vl-* symbol!"
    assert check_lisp_parens(lsp) == 0, "Unbalanced parentheses in QJRouteMac.lsp!"

    assert "(defun qj:offset-poly" in lsp
    assert "(defun c:QJSECT" in lsp
    assert "(defun c:QJPLOTROUTE" in lsp
    assert '"SECT_GFX"' in lsp and '"PLOT_GFX"' in lsp
    assert "QJ_SECT" in lsp and "QJ_PLOT" in lsp

    assert "/api/merge-snapshots" in panel
    assert "btn-merge-json" in html and "file-merge-json" in html
    print("  [PASS] Phase 4 LISP, Panel & UI contracts passed!")


def test_cross_dwg_merge_and_xlsx() -> None:
    snap_1f = {
        "dwg_base": "1F_Plan",
        "dwg_dir": "/tmp/",
        "equipment": [
            {"tag": "AP-01", "name": "1层动力箱", "eqtype": "AP", "zone": "1F", "el": 1.4, "entry": "TOP", "reserve": 1.5, "w": 500, "d": 400, "pt": [0, 0]},
            {"tag": "AP-1F-2", "name": "1层空调箱", "eqtype": "AP", "zone": "1F", "el": 1.4, "entry": "TOP", "reserve": 1.5, "w": 500, "d": 400, "pt": [10000, 0]},
        ],
        "trays": [
            {"id": "T-001", "sys": "P", "w": 300, "h": 150, "type": "CT", "el": 3.6, "zone": "1F", "len_m": 10.0, "pts": [[0, 0], [10000, 0]]},
        ],
        "trenches": [],
        "pipes": [],
        "wells": [],
        "cables": [
            {
                "cid": "WP01", "from": "AP-01", "to": "AP-1F-2", "sys": "P",
                "spec": "ZC-YJV-0.6/1kV-4x25+1x16", "cnt": 2, "od": 26.5,
                "l_tray": 10.0, "l_single": 13.0, "l_total": 26.0,
                "rids": "T-001", "path": "AP-01->T-001->AP-1F-2",
                "pts": [[0, 0], [10000, 0]],
            }
        ],
    }
    snap_2f = {
        "dwg_base": "2F_Plan",
        "dwg_dir": "/tmp/",
        "equipment": [
            {"tag": "AP-01", "name": "2层动力箱", "eqtype": "AP", "zone": "2F", "el": 4.4, "entry": "TOP", "reserve": 1.5, "w": 500, "d": 400, "pt": [0, 0]},
            {"tag": "AP-2F-2", "name": "2层照明箱", "eqtype": "AL", "zone": "2F", "el": 4.4, "entry": "TOP", "reserve": 1.5, "w": 500, "d": 400, "pt": [12000, 0]},
        ],
        "trays": [
            {"id": "T-001", "sys": "P", "w": 400, "h": 150, "type": "CT", "el": 6.6, "zone": "2F", "len_m": 12.0, "pts": [[0, 0], [12000, 0]]},
        ],
        "trenches": [],
        "pipes": [],
        "wells": [],
        "cables": [
            {
                "cid": "WP01", "from": "AP-01", "to": "AP-2F-2", "sys": "P",
                "spec": "ZC-YJV-0.6/1kV-4x50+1x25", "cnt": 1, "od": 33.5,
                "l_tray": 12.0, "l_single": 15.0, "l_total": 15.0,
                "rids": "T-001", "path": "AP-01->T-001->AP-2F-2",
                "pts": [[0, 0], [12000, 0]],
            }
        ],
    }

    merged = merge_snapshots([snap_1f, snap_2f], project_name="综合楼合并汇总")
    assert merged["source_dwgs"] == ["1F_Plan", "2F_Plan"]
    tray_ids = [t["id"] for t in merged["trays"]]
    assert tray_ids == ["1F_Plan:T-001", "2F_Plan:T-001"]
    cab_ids = [c["cid"] for c in merged["cables"]]
    assert cab_ids == ["1F_Plan:WP01", "2F_Plan:WP01"]
    assert merged["cables"][0]["rids"] == "1F_Plan:T-001"
    assert merged["cables"][1]["rids"] == "2F_Plan:T-001"

    rep = QJProjectEngine(merged).analyze()
    assert rep["kpi"]["cable_count"] == 2
    assert abs(rep["kpi"]["total_cable_m"] - 41.0) < 0.1
    assert rep["kpi"]["tray_count"] == 2
    assert rep["cables"][0]["from_name"] == "1层动力箱"
    assert rep["cables"][1]["from_name"] == "2层动力箱"

    with tempfile.TemporaryDirectory() as tmpdir:
        out_xlsx = os.path.join(tmpdir, "merged.xlsx")
        export_excel_report(rep, out_xlsx)
        with zipfile.ZipFile(out_xlsx, "r") as zf:
            shared = zf.read("xl/sharedStrings.xml").decode("utf-8")
            assert "1F_Plan:WP01" in shared and "2F_Plan:WP01" in shared
            assert "1F_Plan:T-001" in shared and "2F_Plan:T-001" in shared
    print("  [PASS] Cross-DWG merge, analysis & Excel export passed!")


if __name__ == "__main__":
    print("Running QJRouteMac Phase 4 regression tests...")
    test_phase4_lsp_and_ui_contracts()
    test_cross_dwg_merge_and_xlsx()
    print("ALL PHASE 4 TESTS PASSED!")
