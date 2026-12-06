#!/usr/bin/env python3
"""
Regression test suite for QJRouteMac v1.3.0 upgrades:
  1. Pure classic AutoLISP + balanced parens
  2. Pipe upgrade confirmation & Local/Whole upgrade prompt in QJCHECK/QJHEAT/QJUPGRADE
  3. QJLINK final parameter summary includes Via + Trace, multi-via picking & session persistence
  4. Equipment Chinese names in EQ_LABEL, QJTABLE, Python analyze() and Excel Sheet 1
  5. Smart non-overlapping label placement (8-neighbor + full-drawing obstacle check)
"""

import os
import re
import sys
import tempfile
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "companion"))

from qj_engine import QJProjectEngine
from qj_xlsx import export_excel_report

LSP_PATH = os.path.join(ROOT, "QJRouteMac.lsp")
DCL_PATH = os.path.join(ROOT, "QJRouteMac.dcl")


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


def test_lisp_and_dcl_v130() -> None:
    lsp = read_text(LSP_PATH)
    dcl = read_text(DCL_PATH)

    code_only = "\n".join(line.split(";", 1)[0] for line in lsp.splitlines())
    assert not re.search(r"\bvl[arx]?-", code_only, re.IGNORECASE), "Found forbidden vl-* symbol!"
    assert check_lisp_parens(lsp) == 0, "Unbalanced parentheses in QJRouteMac.lsp!"

    # 1 & 2. Pipe confirm + QJCHECK/QJHEAT Local/Whole prompt
    assert "(defun qj:parse-pipe-upgrade-input" in lsp
    assert "(defun qj:prompt-upgrade-if-needed" in lsp
    assert lsp.count("(qj:prompt-upgrade-if-needed ") >= 2
    assert "局部打断扩容(L)/整根统一扩容(W)" in lsp
    assert "逐段命令行确认管径(C)" in lsp

    # 3 & 4. QJLINK multi-via + summary
    assert "(defun qj:pick-multi-via" in lsp
    assert "session-via-pts" in lsp
    assert '"VIA_TMP"' in lsp
    assert '必经节点=" (if *QJ-CAB-VIA*' in lsp
    assert '敷设后高亮=" (if *QJ-CAB-TRACE*' in lsp
    assert "依次点选多个必经节点/桥架/电缆沟 (回车结束选点)" in dcl

    # 5. Equipment Chinese names
    assert "(defun qj:format-eq-label" in lsp
    assert "(defun qj:eq-tag-with-name" in lsp
    assert '"起点(含中文名)"' in lsp
    assert '(setq rows (cons (list "设备"' in lsp

    # 6. Smart label collision avoidance
    for fn in ("qj:est-text-size", "qj:text-bbox", "qj:seg-aabb-hit-p",
               "qj:collect-obstacles-near", "qj:pick-best-label-pos", "qj:place-box-label-smart"):
        assert f"(defun {fn}" in lsp, f"Missing smart label helper {fn}"
    print("  [PASS] LISP & DCL v1.3.0 contracts passed!")


def test_equipment_names_in_python_and_xlsx() -> None:
    snapshot = {
        "schema": "QJRouteSnapshot/1.1",
        "drawing": "TestEqNames.dxf",
        "unit": "mm",
        "zones": [],
        "equipment": [
            {"tag": "AP-1F-01", "name": "1层动力总箱", "eqtype": "AP", "zone": "1F", "el": 1.4, "entry": "TOP", "reserve": 1.5, "w": 600, "d": 400, "pt": [0.0, 0.0]},
            {"tag": "AP-1F-02", "name": "空调机房配电箱", "eqtype": "AP", "zone": "1F", "el": 1.4, "entry": "TOP", "reserve": 1.5, "w": 500, "d": 400, "pt": [10000.0, 0.0]},
        ],
        "trays": [
            {"id": "T-001", "sys": "P", "w": 300, "h": 150, "type": "TROUGH", "el": 3.6, "zone": "1F", "len_m": 10.0, "pts": [[0.0, 0.0], [10000.0, 0.0]]},
        ],
        "trenches": [],
        "pipes": [],
        "wells": [],
        "cables": [
            {
                "cid": "WP01", "from": "AP-1F-01", "to": "AP-1F-02", "sys": "P",
                "spec": "ZC-YJV-0.6/1kV-4x25+1x16", "cnt": 1, "od": 26.5,
                "len_m": 13.0, "repcnt": 1, "repstep": 0.0, "feed": "RADIAL",
                "rids": "T-001", "path": "AP-1F-01->T-001->AP-1F-02",
                "pts": [[0.0, 0.0], [10000.0, 0.0]],
            }
        ],
    }

    rep = QJProjectEngine(snapshot).analyze()
    c0 = rep["cables"][0]
    assert c0["from_name"] == "1层动力总箱"
    assert c0["to_name"] == "空调机房配电箱"

    with tempfile.TemporaryDirectory() as tmpdir:
        xlsx_path = os.path.join(tmpdir, "eq_names.xlsx")
        export_excel_report(rep, xlsx_path)
        with zipfile.ZipFile(xlsx_path, "r") as zf:
            shared = zf.read("xl/sharedStrings.xml").decode("utf-8")
            assert "AP-1F-01 (1层动力总箱)" in shared
            assert "AP-1F-02 (空调机房配电箱)" in shared
            assert "电气设备清单" in shared
            assert "设备中文名称" in shared
    print("  [PASS] Equipment Chinese names in Python & Excel passed!")


if __name__ == "__main__":
    print("Running QJRouteMac v1.3.0 regression tests...")
    test_lisp_and_dcl_v130()
    test_equipment_names_in_python_and_xlsx()
    print("ALL v1.3.0 TESTS PASSED!")
