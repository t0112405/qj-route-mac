#!/usr/bin/env python3
"""
Regression test suite for QJRouteMac v1.2.8-Mac:
  1. QJLINK electrical load calculation (Pe, Kx, cosφ, Pc, Ic, Iz) + qj_amp_dlg secondary dialog
  2. QJUPGRADE local split-upgrade fix: uses (qj:get-ent-pts (nth 1 ce)) instead of nil (nth 3 ce)
  3. QJToolbar.swift: removed duplicate 工程量统计 section while keeping CAD 统计表 (QJTABLE)
  4. QJPIPE: DB direct-burial auto-switches Zone to OUT (and back to 1F for indoor methods)
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "companion"))

from qj_engine import calc_voltage_drop_pct

LSP_PATH = os.path.join(ROOT, "QJRouteMac.lsp")
DCL_PATH = os.path.join(ROOT, "QJRouteMac.dcl")
SWIFT_PATH = os.path.join(ROOT, "toolbar_src", "QJToolbar.swift")


def read_text(p: str) -> str:
    with open(p, "r", encoding="utf-8") as f:
        return f.read()


def test_v128_contracts() -> None:
    lsp = read_text(LSP_PATH)
    dcl = read_text(DCL_PATH)
    swift = read_text(SWIFT_PATH)

    # 1. Pure classic AutoLISP: zero vl-*/vla-*/vlax-*/vlr-
    code_only = "\n".join(line.split(";", 1)[0] for line in lsp.splitlines())
    assert not re.search(r"\bvl[arx]?-", code_only, re.IGNORECASE), "Found forbidden vl-* symbol!"

    # 2. QJUPGRADE fixed: zero (nth 3 ce) on CABLES 3-tuple; uses (qj:get-ent-pts (nth 1 ce))
    assert "(nth 3 ce)" not in lsp, "Found buggy (nth 3 ce) in LISP!"
    assert "(qj:get-ent-pts (nth 1 ce))" in lsp

    # 3. QJPIPE DB -> OUT
    assert '(= (car _l) \\"DB\\")' in lsp and '\\"OUT\\"' in lsp

    # 4. QJLINK electrical calc + secondary ampacity dialog
    for k in ("btn_ampacity", "pop_volt", "ed_pe", "ed_kx", "ed_pf", "txt_elec_calc", "lst_amp"):
        assert f'key = "{k}"' in dcl, f"Missing DCL key {k}"
    assert "qj_amp_dlg : dialog" in dcl
    assert "(defun qj:dlg-ampacity" in lsp
    assert "(defun qj:lookup-cable-ampacity" in lsp
    assert "(defun qj:calc-load-current" in lsp

    # 5. QJToolbar deduplicated: no 工程量统计 section, CAD 统计表 kept
    assert 'CmdSection(title: "工程量统计"' not in swift
    assert 'cmd: "QJTABLE"' in swift

    # 6. Python calc_voltage_drop_pct honors explicit volt & pf
    vd_380 = calc_voltage_drop_pct("ZC-YJV-0.6/1kV-4x50+1x25", "P", 100.0, 1, 50.0, pf=0.85, volt=380.0)
    vd_10kv = calc_voltage_drop_pct("ZC-YJV-0.6/1kV-4x50+1x25", "P", 100.0, 1, 50.0, pf=0.85, volt=10000.0)
    assert vd_380 is not None and vd_10kv is not None and vd_10kv < vd_380 * 0.05
    print("  [PASS] All v1.2.8 contracts & electrical calculations verified!")


if __name__ == "__main__":
    print("Running QJRouteMac v1.2.8 regression tests...")
    test_v128_contracts()
    print("ALL v1.2.8 TESTS PASSED!")
