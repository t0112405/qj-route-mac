#!/usr/bin/env python3
"""
Regression test suite for QJRouteMac v1.2.7-Mac:
  1. QJTRAY / QJTRENCH default Centerline ("C") + 45-deg Miter ("M"), non-polluted by QJEDIT
  2. All 9 DCL dialogs have txt_summary & CLI [参数确认] echo
  3. QJUPGRADE lentityp fix + *error* uses command-s cleanly
  4. QJTABLE & QJPANEL/QJEXPORT support box-selected partial scope (qj:pick-scope-scene)
  5. QJToolbar.swift has dedicated 工程量统计 section
  6. CAD-side voltage drop calculation qj:calc-vdrop-pct + KW/VDROP XData + DET table column
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LSP_PATH = os.path.join(ROOT, "QJRouteMac.lsp")
DCL_PATH = os.path.join(ROOT, "QJRouteMac.dcl")
SWIFT_PATH = os.path.join(ROOT, "toolbar_src", "QJToolbar.swift")


def read_text(p: str) -> str:
    with open(p, "r", encoding="utf-8") as f:
        return f.read()


def test_v127_contracts() -> None:
    lsp = read_text(LSP_PATH)
    dcl = read_text(DCL_PATH)
    swift = read_text(SWIFT_PATH)

    # 1. Pure classic AutoLISP: zero vl-*/vla-*/vlax-*/vlr-
    code_only = "\n".join(line.split(";", 1)[0] for line in lsp.splitlines())
    assert not re.search(r"\bvl[arx]?-", code_only, re.IGNORECASE), "Found forbidden vl-* symbol!"

    # 2. lentityp bug fixed & command-s used in error handler
    assert '(nth 1 (assoc (strcase (qj:assoc-get "CID" ckv ""))' not in lsp
    assert "(command-s \"_.UNDO\" \"_End\")" in lsp
    assert "(defun qj:end-tx-impl (in-err-p" in lsp

    # 3. Defaults reset in QJTRAY/QJTRENCH and saved in QJEDIT
    assert '(setq *QJ-TRAY-ALIGN* "C" *QJ-TRAY-BEND* "M")' in lsp
    assert '(setq *QJ-TR-ALIGN* "C")' in lsp
    assert "*QJ-SAVED-ALIGN*" in lsp

    # 4. All 9 dialogs have txt_summary and CLI confirmation echo
    assert dcl.count('key = "txt_summary"') == 9, f"Expected 9 txt_summary in DCL, got {dcl.count('key = \"txt_summary\"')}"
    for tag in ("桥架参数确认", "电缆沟参数确认", "电缆井参数确认", "埋管参数确认",
                "设备参数确认", "节点参数确认", "敷设参数确认", "统计表参数确认"):
        assert tag in lsp, f"Missing CLI confirmation tag: {tag}"

    # 5. Box-selected partial scope for QJTABLE & QJPANEL/QJEXPORT
    assert "(defun qj:scan-scene-ss" in lsp
    assert "(defun qj:pick-scope-scene" in lsp
    assert '(qj:pick-scope-scene "统计")' in lsp
    assert '(qj:pick-scope-scene "导出")' in lsp

    # 6. QJToolbar 工程量统计 section
    assert 'CmdSection(title: "工程量统计"' in swift
    assert 'CmdItem(title: "工程量统计", cmd: "QJSTAT"' in swift

    # 7. CAD-side voltage drop calculation
    assert 'key = "ed_kw"' in dcl
    assert "(defun qj:calc-vdrop-pct" in lsp
    assert '"压降ΔU%"' in lsp
    print("  [PASS] All v1.2.7 contracts verified!")


if __name__ == "__main__":
    print("Running QJRouteMac v1.2.7 regression tests...")
    test_v127_contracts()
    print("ALL v1.2.7 TESTS PASSED!")
