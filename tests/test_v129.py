#!/usr/bin/env python3
"""
Regression test suite for QJRouteMac v1.2.9-Mac:
  1. Pure classic AutoLISP + balanced parens
  2. Unified tray sub-span load profiling (qj:profile-tray-spans)
  3. 8 GB/T 16895.6-2014 ampacity laying conditions + armored (22) & aluminum-alloy (YJLH) cables
  4. Power cable duct 1-cable-per-hole check (used_holes / spare_holes / OVER_CNT) + N+1 auto-upgrade
  5. Aluminum-alloy cable detection (is_al=True) and voltage drop comparison vs Cu
  6. Excel Sheet 4 duct hole reporting & CAD sync CSV UPGRADE_PIPE export
"""

import csv
import os
import re
import sys
import tempfile
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "companion"))

from qj_engine import QJProjectEngine, calc_voltage_drop_pct, parse_spec_metrics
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
            assert depth >= 0, "Unexpected closing parenthesis in LISP!"
    return depth


def test_lisp_and_dcl_contracts() -> None:
    lsp = read_text(LSP_PATH)
    dcl = read_text(DCL_PATH)

    # Pure classic AutoLISP: zero vl-*/vla-*/vlax-*/vlr-
    code_only = "\n".join(line.split(";", 1)[0] for line in lsp.splitlines())
    assert not re.search(r"\bvl[arx]?-", code_only, re.IGNORECASE), "Found forbidden vl-* symbol!"
    assert check_lisp_parens(lsp) == 0, "Unbalanced parentheses in QJRouteMac.lsp!"

    assert '(setq *QJ-VERSION* "1.2.9-Mac")' in lsp
    assert "(defun qj:profile-tray-spans" in lsp
    assert lsp.count("(qj:profile-tray-spans ") >= 2

    # 8 laying conditions + cable catalog additions
    assert "(setq *QJ-AMP-ENV-LIST*" in lsp
    for k in ('"TRAY_P4_35"', '"TRAY_P3_30"', '"TRAY_U4_35"', '"TRAY_U6_40"',
              '"PIPE_IN_30"', '"DUCT_4_25"', '"DB_3_25"', '"AIR_1_30"'):
        assert k in lsp, f"Missing ampacity laying env key {k}"
    for cab in ("ZC-YJV22-", "WDZN-YJY22-", "ZC-YJLHV-", "ZC-YJLHV22-"):
        assert cab in lsp, f"Missing cable catalog entry {cab}"

    # DCL controls
    for k in ("pop_amp_env", "ed_klay", "pop_amp_cat"):
        assert f'key = "{k}"' in dcl, f"Missing DCL key {k}"
    assert "GB/T 16895.6-2014" in dcl
    print("  [PASS] LISP & DCL v1.2.9 contracts passed!")


def test_aluminum_and_voltage_drop() -> None:
    cores_al, sec_al, od_al, is_al = parse_spec_metrics("ZC-YJLHV22-0.6/1kV-4x120+1x70")
    assert (cores_al, sec_al, is_al) == (4, 120.0, True) and od_al > 35.0
    cores_cu, sec_cu, od_cu, is_cu_al = parse_spec_metrics("ZC-YJV22-0.6/1kV-4x120+1x70")
    assert (cores_cu, sec_cu, is_cu_al) == (4, 120.0, False) and od_cu > 35.0

    vd_cu = calc_voltage_drop_pct("ZC-YJV22-0.6/1kV-4x120+1x70", "P", 100.0, 1, 100.0, pf=0.85, volt=380.0)
    vd_al = calc_voltage_drop_pct("ZC-YJLHV22-0.6/1kV-4x120+1x70", "P", 100.0, 1, 100.0, pf=0.85, volt=380.0)
    assert vd_cu is not None and vd_al is not None and vd_al > vd_cu * 1.4
    print(f"  [PASS] Aluminum alloy parsing & dU% ({vd_al:.2f}% > Cu {vd_cu:.2f}%) passed!")


def test_duct_n_plus_1_and_tray_spans_and_xlsx() -> None:
    snapshot = {
        "schema": "QJRouteSnapshot/1.1",
        "drawing": "Drawing1.dxf",
        "unit": "mm",
        "zones": [],
        "panels": [
            {"id": "AP-1F-01", "sys": "P", "el": 1.2, "zone": "1F", "pt": [0.0, 0.0]},
            {"id": "AP-1F-02", "sys": "P", "el": 1.2, "zone": "1F", "pt": [10000.0, 0.0]},
        ],
        "trays": [
            {
                "id": "T-001", "sys": "P", "w": 400, "h": 150, "type": "TROUGH",
                "el": 3.6, "zone": "1F", "len_m": 10.0,
                "pts": [[0.0, 0.0], [10000.0, 0.0]],
            }
        ],
        "trenches": [],
        "pipes": [
            {
                "id": "P-002", "sys": "P", "mat": "SC", "dn": 100, "cnt": 1, "lay": "FC",
                "el1": -0.2, "el2": -0.2, "zone": "1F", "bends": 1, "len_m": 12.0,
                "pts": [[0.0, -2000.0], [12000.0, -2000.0]],
            },
            {
                "id": "P-C01", "sys": "C", "mat": "SC", "dn": 50, "cnt": 1, "lay": "FC",
                "el1": -0.2, "el2": -0.2, "zone": "1F", "bends": 0, "len_m": 8.0,
                "pts": [[0.0, -4000.0], [8000.0, -4000.0]],
            },
        ],
        "wells": [],
        "cables": [
            {
                "cid": "WP01", "from": "AP-1F-01", "to": "AP-1F-02", "sys": "P",
                "spec": "ZC-YJV-0.6/1kV-4x120+1x70", "cnt": 4, "od": 46.5,
                "len_m": 15.0, "repcnt": 1, "repstep": 0.0, "feed": "RADIAL",
                "rids": "T-001", "path": "AP-1F-01->T-001->AP-1F-02",
                "pts": [[0.0, 0.0], [4000.0, 0.0]],
            },
            {
                "cid": "WP02", "from": "AP-1F-01", "to": "AP-1F-02", "sys": "P",
                "spec": "ZC-YJV-0.6/1kV-4x120+1x70", "cnt": 4, "od": 46.5,
                "len_m": 15.0, "repcnt": 1, "repstep": 0.0, "feed": "RADIAL",
                "rids": "T-001", "path": "AP-1F-01->T-001->AP-1F-02",
                "pts": [[5000.0, 0.0], [10000.0, 0.0]],
            },
            {
                "cid": "WP03", "from": "AP-1F-01", "to": "AP-1F-02", "sys": "P",
                "spec": "ZC-YJV22-0.6/1kV-4x120+1x70", "cnt": 4, "od": 49.5,
                "len_m": 15.0, "repcnt": 1, "repstep": 0.0, "feed": "RADIAL",
                "rids": "T-001", "path": "AP-1F-01->T-001->AP-1F-02",
                "pts": [[5000.0, 0.0], [10000.0, 0.0]],
            },
            {
                "cid": "WP04", "from": "AP-1F-01", "to": "AP-1F-02", "sys": "P",
                "spec": "ZC-YJLHV22-0.6/1kV-4x120+1x70", "cnt": 3, "od": 49.5,
                "len_m": 18.0, "repcnt": 1, "repstep": 0.0, "feed": "RADIAL",
                "rids": "P-002", "path": "AP-1F-01->P-002->AP-1F-02",
                "pts": [[0.0, -2000.0], [12000.0, -2000.0]],
            },
            {
                "cid": "WC01", "from": "AP-1F-01", "to": "AP-1F-02", "sys": "C",
                "spec": "ZRC-KVV-450/750V-4x1.5", "cnt": 3, "od": 9.8,
                "len_m": 12.0, "repcnt": 1, "repstep": 0.0, "feed": "RADIAL",
                "rids": "P-C01", "path": "AP-1F-01->P-C01->AP-1F-02",
                "pts": [[0.0, -4000.0], [8000.0, -4000.0]],
            },
        ],
    }

    eng = QJProjectEngine(snapshot)
    rep = eng.analyze()

    # T-001 has WP01 (left half) and WP02+WP03 (right half): peak fill <= 40%, status OK
    t001 = next(t for t in rep["trays"] if t["id"] == "T-001")
    assert t001["status"] != "OVER" and t001["fill_pct"] < 40.0, f"Unexpected T-001 fill: {t001}"

    # P-002: 1xSC100 carrying 3 power cables -> OVER_CNT, used=3, spare=-2, rec_cnt=4 (N+1)
    p002 = next(p for p in rep["pipes"] if p["id"] == "P-002")
    assert p002["used_holes"] == 3
    assert p002["spare_holes"] == -2
    assert p002["rec_cnt"] == 4, f"Expected N+1=4, got {p002['rec_cnt']}"
    assert p002["status"] == "OVER_CNT"

    # P-C01: control pipe allowed multiple small cables -> used=1, spare=0, WARN (not OVER_CNT!)
    pc01 = next(p for p in rep["pipes"] if p["id"] == "P-C01")
    assert pc01["used_holes"] == 1
    assert pc01["spare_holes"] == 0
    assert pc01["status"] == "WARN", f"Expected WARN (0 spare), got {pc01['status']}"

    with tempfile.TemporaryDirectory() as tmpdir:
        xlsx_path = os.path.join(tmpdir, "out.xlsx")
        export_excel_report(rep, xlsx_path)
        assert os.path.isfile(xlsx_path)
        with zipfile.ZipFile(xlsx_path, "r") as zf:
            shared = zf.read("xl/sharedStrings.xml").decode("utf-8")
            assert "已占孔数" in shared and "空余孔数" in shared
            assert "管孔不足(缺2孔)" in shared
            assert "4xDN100" in shared

        # Upgrade + CAD sync CSV
        upg = eng.apply_auto_upgrades()
        assert upg["upgraded_pipes"] == 1
        assert eng.data["pipes"][0]["cnt"] == 4

        csv_path = os.path.join(tmpdir, "cad_sync.csv")
        eng.export_cad_sync_csv(csv_path)
        with open(csv_path, "r", encoding="utf-8") as cf:
            rows = list(csv.reader(cf))
        assert ["UPGRADE_PIPE", "P-002", "100", "4"] in rows, f"Missing N+1 UPGRADE_PIPE row: {rows}"

    print("  [PASS] Power duct 1-per-hole N+1 check, Excel Sheet 4 & CAD sync CSV passed!")


if __name__ == "__main__":
    print("Running QJRouteMac v1.2.9 regression tests...")
    test_lisp_and_dcl_contracts()
    test_aluminum_and_voltage_drop()
    test_duct_n_plus_1_and_tray_spans_and_xlsx()
    print("ALL v1.2.9 TESTS PASSED!")
