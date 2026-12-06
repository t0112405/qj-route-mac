#!/usr/bin/env python3
"""
QJRouteMac — 零依赖纯 Python 原生多 Sheet Excel (.xlsx) 工程报表生成器
无需安装 openpyxl/xlsxwriter，直接生成标准 OOXML .xlsx 文件：
  - Sheet 1: 电缆清册明细 (含 2.5D 分段算量、压降、互斥组与 SUM 合计公式)
  - Sheet 2: 电缆采购汇总 (含跨表 SUMIF 公式按规格自动汇总)
  - Sheet 3: 桥架与电缆沟BOM (含支吊架估算、填充率状态与推荐扩容规格)
  - Sheet 4: 埋管与电缆井清单 (含穿管率、弯头数、过线盒限值校核与推荐管径)
  - Sheet 5: 全图工程自检报告 (分级高亮错误/警告及可执行修复建议)
"""

from __future__ import annotations

import datetime
import math
import zipfile
from xml.sax.saxutils import escape as xml_escape


def _col_letter(idx_1based: int) -> str:
    res = ""
    n = idx_1based
    while n > 0:
        n, rem = divmod(n - 1, 26)
        res = chr(65 + rem) + res
    return res


def _display_width(text: str) -> float:
    w = 0.0
    for ch in str(text):
        w += 2.15 if ord(ch) > 127 else 1.05
    return w


class _SharedStrings:
    def __init__(self) -> None:
        self._map: dict[str, int] = {}
        self._list: list[str] = []

    def intern(self, s: str) -> int:
        if s not in self._map:
            self._map[s] = len(self._list)
            self._list.append(s)
        return self._map[s]

    def to_xml(self) -> str:
        items = "".join(f'<si><t xml:space="preserve">{xml_escape(s)}</t></si>' for s in self._list)
        n = len(self._list)
        return (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            f'<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="{n}" uniqueCount="{n}">'
            f"{items}</sst>"
        )


def _styles_xml() -> str:
    # Style indices (xf):
    #  0: body left text
    #  1: title banner (14pt bold navy on #EAF1F8)
    #  2: subtitle meta (9.5pt slate)
    #  3: header (10pt bold white on #1B365D, centered, wrap)
    #  4: number 0.00 (right)
    #  5: integer #,##0 (center)
    #  6: percent 0.0% (right)
    #  7: status OK (green bold on #DCFCE7, center)
    #  8: status WARN (amber bold on #FEF3C7, center)
    #  9: status OVER/ERROR (red bold on #FEE2E2, center)
    # 10: total text (bold navy on #E2E8F0, center)
    # 11: total num 0.00 (bold navy on #E2E8F0, right)
    # 12: total int #,##0 (bold navy on #E2E8F0, center)
    # 13: body center text
    # 14: section subheader (10.5pt bold navy on #DCE6F1, left)
    return """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <numFmts count="3">
    <numFmt numFmtId="164" formatCode="0.00"/>
    <numFmt numFmtId="165" formatCode="#,##0"/>
    <numFmt numFmtId="166" formatCode="0.0%"/>
  </numFmts>
  <fonts count="8">
    <font><sz val="10"/><color rgb="FF1F2937"/><name val="PingFang SC"/></font>
    <font><b/><sz val="14"/><color rgb="FF1B365D"/><name val="PingFang SC"/></font>
    <font><sz val="9"/><color rgb="FF4B5563"/><name val="PingFang SC"/></font>
    <font><b/><sz val="10"/><color rgb="FFFFFFFF"/><name val="PingFang SC"/></font>
    <font><b/><sz val="10"/><color rgb="FF166534"/><name val="PingFang SC"/></font>
    <font><b/><sz val="10"/><color rgb="FF92400E"/><name val="PingFang SC"/></font>
    <font><b/><sz val="10"/><color rgb="FF991B1B"/><name val="PingFang SC"/></font>
    <font><b/><sz val="10"/><color rgb="FF1B365D"/><name val="PingFang SC"/></font>
  </fonts>
  <fills count="9">
    <fill><patternFill patternType="none"/></fill>
    <fill><patternFill patternType="gray125"/></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFEAF1F8"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FF1B365D"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFDCFCE7"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFFEF3C7"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFFEE2E2"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFE2E8F0"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFDCE6F1"/><bgColor indexed="64"/></patternFill></fill>
  </fills>
  <borders count="3">
    <border><left/><right/><top/><bottom/><diagonal/></border>
    <border>
      <left style="thin"><color rgb="FFCBD5E1"/></left>
      <right style="thin"><color rgb="FFCBD5E1"/></right>
      <top style="thin"><color rgb="FFCBD5E1"/></top>
      <bottom style="thin"><color rgb="FFCBD5E1"/></bottom>
      <diagonal/>
    </border>
    <border>
      <left style="thin"><color rgb="FF94A3B8"/></left>
      <right style="thin"><color rgb="FF94A3B8"/></right>
      <top style="medium"><color rgb="FF1B365D"/></top>
      <bottom style="medium"><color rgb="FF1B365D"/></bottom>
      <diagonal/>
    </border>
  </borders>
  <cellStyleXfs count="1">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>
  </cellStyleXfs>
  <cellXfs count="15">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>
    <xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>
    <xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>
    <xf numFmtId="0" fontId="3" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf>
    <xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>
    <xf numFmtId="165" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="166" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>
    <xf numFmtId="0" fontId="4" fillId="4" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="0" fontId="5" fillId="5" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="0" fontId="6" fillId="6" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="0" fontId="7" fillId="7" borderId="2" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="164" fontId="7" fillId="7" borderId="2" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>
    <xf numFmtId="165" fontId="7" fillId="7" borderId="2" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="0" fontId="7" fillId="8" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>
  </cellXfs>
</styleSheet>"""


class _SheetBuilder:
    def __init__(self, name: str, ss: _SharedStrings) -> None:
        self.name = name
        self.ss = ss
        self.rows: list[tuple[int, float | None, list[tuple[int, str, object, int, str | None]]]] = []
        self.merges: list[str] = []
        self.col_widths: dict[int, float] = {}
        self.freeze_row = 3
        self.autofilter_ref: str | None = None
        self._cur_row = 0

    def _track_w(self, col: int, val: object) -> None:
        w = min(48.0, max(8.0, _display_width(str(val)) + 3.0))
        if w > self.col_widths.get(col, 0.0):
            self.col_widths[col] = w

    def add_banner(self, title: str, subtitle: str, ncols: int) -> None:
        r1 = self._cur_row + 1
        self._cur_row = r1
        cells1 = [(1, "s", title, 1, None)]
        for c in range(2, ncols + 1):
            cells1.append((c, "s", "", 1, None))
        self.rows.append((r1, 28.0, cells1))
        self.merges.append(f"A{r1}:{_col_letter(ncols)}{r1}")

        r2 = self._cur_row + 1
        self._cur_row = r2
        cells2 = [(1, "s", subtitle, 2, None)]
        self.rows.append((r2, 19.0, cells2))
        self.merges.append(f"A{r2}:{_col_letter(ncols)}{r2}")

    def add_section_header(self, title: str, ncols: int) -> int:
        r = self._cur_row + 1
        self._cur_row = r
        cells = [(1, "s", title, 14, None)]
        for c in range(2, ncols + 1):
            cells.append((c, "s", "", 14, None))
        self.rows.append((r, 22.0, cells))
        self.merges.append(f"A{r}:{_col_letter(ncols)}{r}")
        return r

    def add_blank(self) -> int:
        self._cur_row += 1
        self.rows.append((self._cur_row, 10.0, []))
        return self._cur_row

    def add_headers(self, headers: list[str], set_autofilter: bool = False) -> int:
        r = self._cur_row + 1
        self._cur_row = r
        cells = []
        for idx, h in enumerate(headers, 1):
            cells.append((idx, "s", h, 3, None))
            self._track_w(idx, h)
        self.rows.append((r, 26.0, cells))
        if set_autofilter:
            self.autofilter_ref = f"A{r}:{_col_letter(len(headers))}{r}"
        return r

    def add_row(self, specs: list[tuple[object, int, str | None]], height: float = 20.0) -> int:
        """Each spec is (value, style_id, formula_or_None)."""
        r = self._cur_row + 1
        self._cur_row = r
        cells = []
        for idx, (val, st, formula) in enumerate(specs, 1):
            if formula is not None:
                cells.append((idx, "f", val, st, formula))
                self._track_w(idx, f"{val:.2f}" if isinstance(val, float) else str(val))
            elif isinstance(val, (int, float)) and not isinstance(val, bool):
                cells.append((idx, "n", val, st, None))
                self._track_w(idx, f"{val:.2f}" if isinstance(val, float) else str(val))
            else:
                s = "" if val is None else str(val)
                cells.append((idx, "s", s, st, None))
                self._track_w(idx, s)
        self.rows.append((r, height, cells))
        return r

    def to_xml(self) -> str:
        cols_xml = ""
        if self.col_widths:
            col_tags = []
            for c in sorted(self.col_widths):
                w = round(self.col_widths[c], 1)
                col_tags.append(f'<col min="{c}" max="{c}" width="{w}" customWidth="1"/>')
            cols_xml = f"<cols>{''.join(col_tags)}</cols>"

        rows_xml = []
        for r_idx, ht, cells in self.rows:
            ht_attr = f' ht="{ht}" customHeight="1"' if ht else ""
            c_xml = []
            for col, kind, val, st, formula in cells:
                ref = f"{_col_letter(col)}{r_idx}"
                if kind == "f":
                    cached = "" if val is None else f"<v>{val}</v>"
                    c_xml.append(f'<c r="{ref}" s="{st}"><f>{xml_escape(formula or "")}</f>{cached}</c>')
                elif kind == "n":
                    c_xml.append(f'<c r="{ref}" s="{st}"><v>{val}</v></c>')
                else:
                    si = self.ss.intern(str(val))
                    c_xml.append(f'<c r="{ref}" t="s" s="{st}"><v>{si}</v></c>')
            rows_xml.append(f'<row r="{r_idx}"{ht_attr}>{"".join(c_xml)}</row>')

        merge_xml = ""
        if self.merges:
            m_tags = "".join(f'<mergeCell ref="{m}"/>' for m in self.merges)
            merge_xml = f'<mergeCells count="{len(self.merges)}">{m_tags}</mergeCells>'

        af_xml = f'<autoFilter ref="{self.autofilter_ref}"/>' if self.autofilter_ref else ""

        pane_xml = ""
        if self.freeze_row > 0:
            pane_xml = (
                f'<sheetViews><sheetView workbookViewId="0">'
                f'<pane ySplit="{self.freeze_row}" topLeftCell="A{self.freeze_row + 1}" '
                f'activePane="bottomLeft" state="frozen"/>'
                f"</sheetView></sheetViews>"
            )
        else:
            pane_xml = '<sheetViews><sheetView workbookViewId="0"/></sheetViews>'

        return (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            f"{pane_xml}{cols_xml}"
            f"<sheetData>{''.join(rows_xml)}</sheetData>"
            f"{af_xml}{merge_xml}"
            "</worksheet>"
        )


def export_excel_report(report_data: dict, out_path: str) -> str:
    """Generate a 5-sheet styled .xlsx report from analyzed QJRouteMac project data."""
    ss = _SharedStrings()
    now_str = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    dwg_base = report_data.get("dwg_base") or "QJRouteMac"
    k_wave = float(report_data.get("k_wave", 1.025))
    subtitle = f"工程图纸: {dwg_base}  |  导出时间: {now_str}  |  波形系数 K={k_wave:.3f}  |  生成工具: QJRouteMac v1.2.0-Mac"

    cables: list[dict] = report_data.get("cables", [])
    trays: list[dict] = report_data.get("trays", [])
    riser_trays: list[dict] = report_data.get("riser_trays", [])
    trenches: list[dict] = report_data.get("trenches", [])
    pipes: list[dict] = report_data.get("pipes", [])
    wells: list[dict] = report_data.get("wells", [])
    equipment: list[dict] = report_data.get("equipment", [])
    issues: list[dict] = report_data.get("issues", [])
    eq_name_map = {
        str(eq.get("tag") or "").strip().upper(): str(eq.get("name") or "").strip()
        for eq in equipment
    }

    def _fmt_eq(tag: str, fallback_name: str = "") -> str:
        t = (tag or "").strip()
        nm = (fallback_name or eq_name_map.get(t.upper(), "")).strip()
        return f"{t} ({nm})" if nm and nm.upper() != t.upper() else t

    # ------------------------------------------------------------------
    # Sheet 1: 电缆清册明细
    # ------------------------------------------------------------------
    s1 = _SheetBuilder("电缆清册明细", ss)
    h1 = [
        "电缆编号", "起点设备(含中文名)", "终点设备(含中文名)", "系统", "电缆型号规格", "根数", "外径(mm)",
        "桥架(m)", "电缆沟(m)", "埋管(m)", "垂直(m)", "引出(m)", "端头预留(m)", "过井盘留(m)",
        "波形系数", "单根长(m)", "总长(m)", "压降ΔU%", "互斥组", "途径路由"
    ]
    s1.add_banner("电缆自动敷设清册及 2.5D 分段算量明细表", subtitle, len(h1))
    s1.add_headers(h1, set_autofilter=True)
    c_start_row = 4
    for c in cables:
        vd = c.get("vdrop_pct")
        vd_st = 4 if vd is None else (9 if vd > 5.0 else (8 if vd > 3.5 else 7))
        vd_val = "" if vd is None else f"{vd:.2f}%"
        s1.add_row([
            (c.get("cid", ""), 13, None),
            (_fmt_eq(c.get("from", ""), c.get("from_name", "")), 0, None),
            (_fmt_eq(c.get("to", ""), c.get("to_name", "")), 0, None),
            (c.get("sys", "P"), 13, None),
            (c.get("spec", ""), 0, None),
            (int(c.get("cnt", 1)), 5, None),
            (round(float(c.get("od", 20.0)), 1), 4, None),
            (round(float(c.get("l_tray", 0.0)), 2), 4, None),
            (round(float(c.get("l_trench", 0.0)), 2), 4, None),
            (round(float(c.get("l_pipe", 0.0)), 2), 4, None),
            (round(float(c.get("l_vert", 0.0)), 2), 4, None),
            (round(float(c.get("l_drop", 0.0)), 2), 4, None),
            (round(float(c.get("l_term", 0.0)), 2), 4, None),
            (round(float(c.get("l_well", 0.0)), 2), 4, None),
            (round(float(c.get("k_wave", k_wave)), 3), 4, None),
            (round(float(c.get("l_single", 0.0)), 2), 4, None),
            (round(float(c.get("l_total", 0.0)), 2), 4, None),
            (vd_val, vd_st if vd is not None else 13, None),
            (c.get("mutex", ""), 13, None),
            (c.get("path", ""), 0, None),
        ])
    c_end_row = max(c_start_row, c_start_row + len(cables) - 1)
    tot_cnt = sum(int(c.get("cnt", 1)) for c in cables)
    tot_tray = round(sum(float(c.get("l_tray", 0.0)) for c in cables), 2)
    tot_trench = round(sum(float(c.get("l_trench", 0.0)) for c in cables), 2)
    tot_pipe = round(sum(float(c.get("l_pipe", 0.0)) for c in cables), 2)
    tot_vert = round(sum(float(c.get("l_vert", 0.0)) for c in cables), 2)
    tot_drop = round(sum(float(c.get("l_drop", 0.0)) for c in cables), 2)
    tot_term = round(sum(float(c.get("l_term", 0.0)) for c in cables), 2)
    tot_well = round(sum(float(c.get("l_well", 0.0)) for c in cables), 2)
    tot_single = round(sum(float(c.get("l_single", 0.0)) for c in cables), 2)
    tot_all = round(sum(float(c.get("l_total", 0.0)) for c in cables), 2)
    if cables:
        s1.add_row([
            ("合计", 10, None), (f"{len(cables)} 回路", 10, None), ("", 10, None), ("", 10, None), ("", 10, None),
            (tot_cnt, 12, f"SUM(F{c_start_row}:F{c_end_row})"), ("", 10, None),
            (tot_tray, 11, f"SUM(H{c_start_row}:H{c_end_row})"),
            (tot_trench, 11, f"SUM(I{c_start_row}:I{c_end_row})"),
            (tot_pipe, 11, f"SUM(J{c_start_row}:J{c_end_row})"),
            (tot_vert, 11, f"SUM(K{c_start_row}:K{c_end_row})"),
            (tot_drop, 11, f"SUM(L{c_start_row}:L{c_end_row})"),
            (tot_term, 11, f"SUM(M{c_start_row}:M{c_end_row})"),
            (tot_well, 11, f"SUM(N{c_start_row}:N{c_end_row})"),
            ("", 10, None),
            (tot_single, 11, f"SUM(P{c_start_row}:P{c_end_row})"),
            (tot_all, 11, f"SUM(Q{c_start_row}:Q{c_end_row})"),
            ("", 10, None), ("", 10, None), ("", 10, None),
        ], height=23.0)

    if equipment:
        s1.add_blank()
        s1.add_section_header(f"电气设备清单 (共 {len(equipment)} 台)", len(h1))
        s1.add_headers(["设备位号", "设备中文名称", "类型", "楼层分区", "安装标高(m)", "进线方式", "端头预留(m)", "宽W(mm)", "深D(mm)"] + [""] * (len(h1) - 9))
        for eq in equipment:
            s1.add_row([
                (eq.get("tag", ""), 13, None),
                (eq.get("name", ""), 0, None),
                (eq.get("eqtype", "AP"), 13, None),
                (eq.get("zone", "1F"), 13, None),
                (f"{float(eq.get('el', 0.0)):+.2f}", 13, None),
                (eq.get("entry", "TOP"), 13, None),
                (round(float(eq.get("reserve", 1.5)), 2), 4, None),
                (int(float(eq.get("w", 500))), 5, None),
                (int(float(eq.get("d", 400))), 5, None),
            ] + [("", 0, None)] * (len(h1) - 9))

    # ------------------------------------------------------------------
    # Sheet 2: 电缆采购汇总 (with live SUMIF / COUNTIF formulas!)
    # ------------------------------------------------------------------
    s2 = _SheetBuilder("电缆采购汇总", ss)
    h2 = ["序号", "电缆型号规格", "系统类别", "回路数", "总根数", "汇总长度 (m)", "备注"]
    s2.add_banner("电缆工程量按型号规格采购汇总表", subtitle, len(h2))
    s2.add_headers(h2, set_autofilter=True)
    spec_groups: dict[str, dict] = {}
    for c in cables:
        sp = c.get("spec") or "未指定型号"
        g = spec_groups.setdefault(sp, {"sys": set(), "circuits": 0, "cnt": 0, "len": 0.0})
        g["sys"].add(c.get("sys", "P"))
        g["circuits"] += 1
        g["cnt"] += int(c.get("cnt", 1))
        g["len"] += float(c.get("l_total", 0.0))
    s2_start = 4
    for idx, (sp, g) in enumerate(sorted(spec_groups.items()), 1):
        r = s2_start + idx - 1
        if cables:
            f_cir = f"COUNTIF('电缆清册明细'!$E${c_start_row}:$E${c_end_row},B{r})"
            f_cnt = f"SUMIF('电缆清册明细'!$E${c_start_row}:$E${c_end_row},B{r},'电缆清册明细'!$F${c_start_row}:$F${c_end_row})"
            f_len = f"SUMIF('电缆清册明细'!$E${c_start_row}:$E${c_end_row},B{r},'电缆清册明细'!$Q${c_start_row}:$Q${c_end_row})"
        else:
            f_cir = f_cnt = f_len = None
        s2.add_row([
            (idx, 5, None),
            (sp, 0, None),
            ("/".join(sorted(g["sys"])), 13, None),
            (g["circuits"], 5, f_cir),
            (g["cnt"], 5, f_cnt),
            (round(g["len"], 2), 4, f_len),
            ("含端头预留、过井盘留及波形系数", 0, None),
        ])
    if spec_groups:
        s2_end = s2_start + len(spec_groups) - 1
        s2.add_row([
            ("合计", 10, None), (f"{len(spec_groups)} 种型号", 10, None), ("", 10, None),
            (len(cables), 12, f"SUM(D{s2_start}:D{s2_end})"),
            (tot_cnt, 12, f"SUM(E{s2_start}:E{s2_end})"),
            (tot_all, 11, f"SUM(F{s2_start}:F{s2_end})"),
            ("", 10, None),
        ], height=23.0)

    # ------------------------------------------------------------------
    # Sheet 3: 桥架与电缆沟BOM
    # ------------------------------------------------------------------
    s3 = _SheetBuilder("桥架与电缆沟BOM", ss)
    h3 = [
        "类别", "编号", "系统", "类型", "规格(W×H mm)", "标高(m)", "区域",
        "长度(m)", "估算支吊架(副)", "穿缆根数", "填充率", "限值", "状态", "推荐扩容规格"
    ]
    s3.add_banner("桥架与电缆沟工程量、支吊架估算及填充率校核表", subtitle, len(h3))
    s3.add_headers(h3, set_autofilter=True)
    t_start = 4
    tot_t_len = 0.0
    tot_hangers = 0
    for t in trays:
        zm = max(1, int(t.get("zone_mult", 1) or 1))
        length_m = round(float(t.get("len_m", 0.0)) * zm, 2)
        hangers = max(1, math.ceil(length_m / 1.8)) if length_m > 0 else 0
        tot_t_len += length_m
        tot_hangers += hangers
        pct = float(t.get("fill_pct", 0.0)) / 100.0
        lim = float(t.get("fill_lim", 40.0)) / 100.0
        st = t.get("status", "OK")
        st_idx = 9 if st == "OVER" else (8 if st == "WARN" else 7)
        st_lbl = "超载" if st == "OVER" else ("预警" if st == "WARN" else "安全")
        rec = f"{int(t['rec_w'])}x{int(t['rec_h'])}" if st == "OVER" and t.get("rec_w") else "-"
        el_str = f"{float(t.get('el1', 3.6)):+.2f}"
        if abs(float(t.get("el2", t.get("el1", 3.6))) - float(t.get("el1", 3.6))) > 0.02:
            el_str += f"→{float(t.get('el2', 3.6)):+.2f}"
        s3.add_row([
            ("桥架", 13, None), (t.get("id", ""), 13, None), (t.get("sys", "P"), 13, None),
            (t.get("ttype", "CT"), 13, None), (f"{int(float(t.get('w', 300)))}x{int(float(t.get('h', 150)))}", 13, None),
            (el_str, 13, None), (f"{t.get('zone', '1F')} (×{zm})" if zm > 1 else str(t.get("zone", "1F")), 13, None),
            (length_m, 4, None), (hangers, 5, None), (int(t.get("cable_cnt", 0)), 5, None),
            (round(pct, 4), 6, None), (round(lim, 4), 6, None), (st_lbl, st_idx, None), (rec, 13, None),
        ])
    for rt in riser_trays:
        length_m = round(float(rt.get("len_m", 0.0)), 2)
        hangers = max(1, math.ceil(length_m / 1.5)) if length_m > 0 else 0
        tot_t_len += length_m
        tot_hangers += hangers
        pct = float(rt.get("fill_pct", 0.0)) / 100.0
        lim = float(rt.get("fill_lim", 40.0)) / 100.0
        st = rt.get("status", "OK")
        st_idx = 9 if st == "OVER" else (8 if st == "WARN" else 7)
        st_lbl = "超载" if st == "OVER" else ("预警" if st == "WARN" else "安全")
        rec = f"{int(rt['rec_w'])}x{int(rt['rec_h'])}" if st == "OVER" and rt.get("rec_w") else "-"
        el_str = f"{float(rt.get('min_el', 0.0)):+.2f}→{float(rt.get('max_el', 0.0)):+.2f}"
        feed_lbl = "树干" if rt.get("feed") == "TRUNK" else "放射"
        s3.add_row([
            ("竖井桥架", 13, None), (rt.get("portal", ""), 13, None), (rt.get("sys", "ALL"), 13, None),
            (feed_lbl, 13, None), (f"{int(rt.get('w', 300))}x{int(rt.get('h', 150))}", 13, None),
            (el_str, 13, None), (rt.get("zone", "1F"), 13, None),
            (length_m, 4, None), (hangers, 5, None), (int(rt.get("cable_cnt", 0)), 5, None),
            (round(pct, 4), 6, None), (round(lim, 4), 6, None), (st_lbl, st_idx, None), (rec, 13, None),
        ])
    for tr in trenches:
        zm = max(1, int(tr.get("zone_mult", 1) or 1))
        length_m = round(float(tr.get("len_m", 0.0)) * zm, 2)
        tiers = int(tr.get("tiers", 2))
        brackets = max(1, math.ceil(length_m / 1.0)) * tiers if length_m > 0 else 0
        tot_t_len += length_m
        tot_hangers += brackets
        zone_lbl = f"{tr.get('zone', 'OUT')} (×{zm})" if zm > 1 else str(tr.get("zone", "OUT"))
        s3.add_row([
            ("电缆沟", 13, None), (tr.get("id", ""), 13, None), (tr.get("sys", "ALL"), 13, None),
            (f"{tiers}层支架", 13, None), (f"{int(float(tr.get('w', 600)))}x{int(float(tr.get('h', 800)))}", 13, None),
            (f"{float(tr.get('el1', -0.8)):+.2f}", 13, None), (zone_lbl, 13, None),
            (length_m, 4, None), (brackets, 5, None), (int(tr.get("cable_cnt", 0)), 5, None),
            ("-", 13, None), ("-", 13, None), ("正常", 7, None), ("-", 13, None),
        ])
    row_cnt_3 = len(trays) + len(riser_trays) + len(trenches)
    if row_cnt_3:
        t_end = t_start + row_cnt_3 - 1
        s3.add_row([
            ("合计", 10, None), (f"{len(trays)}桥架/{len(trenches)}沟", 10, None),
            ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None),
            (round(tot_t_len, 2), 11, f"SUM(H{t_start}:H{t_end})"),
            (tot_hangers, 12, f"SUM(I{t_start}:I{t_end})"),
            ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None),
        ], height=23.0)

    # ------------------------------------------------------------------
    # Sheet 4: 埋管与电缆井清单
    # ------------------------------------------------------------------
    s4 = _SheetBuilder("埋管与电缆井清单", ss)
    h4 = [
        "编号", "系统", "管材规格", "并行管数", "敷设方式", "标高(m)", "单管长(m)",
        "折算总长(m)", "弯头数", "无盒限长(m)", "穿缆根数", "已占孔数", "空余孔数",
        "穿管率", "规范状态", "推荐管径/管数"
    ]
    s4.add_banner("埋管/保护管穿管率、一孔一缆、弯头校核及电缆井材料清单", subtitle, len(h4))
    s4.add_headers(h4, set_autofilter=True)
    p_start = 4
    tot_p_len = 0.0
    for p in pipes:
        pcnt = int(p.get("cnt", 1))
        zm = max(1, int(p.get("zone_mult", 1) or 1))
        slen = round(float(p.get("len_m", 0.0)), 2)
        tlen = round(slen * pcnt * zm, 2)
        tot_p_len += tlen
        pct = float(p.get("fill_pct", 0.0)) / 100.0
        used_holes = int(p.get("used_holes", p.get("cable_cnt", 0)))
        spare_holes = int(p.get("spare_holes", pcnt - used_holes))
        rec_cnt = int(p.get("rec_cnt", pcnt) or pcnt)
        rec_dn_val = int(p.get("rec_dn") or float(p.get("dn", 50)))
        st = p.get("status", "OK")
        if st == "OVER_CNT":
            st_idx = 9
            st_lbl = f"管孔不足(缺{abs(spare_holes)}孔)"
            rec_spec = f"{rec_cnt}xDN{rec_dn_val}"
        elif st in ("OVER_FILL", "OVER_DIA"):
            st_idx, st_lbl = 9, ("穿管超载" if st == "OVER_FILL" else "管径<1.5D")
            rec_spec = f"{rec_cnt}xDN{rec_dn_val}" if rec_cnt != pcnt else f"DN{rec_dn_val}"
        elif st in ("OVER_BEND", "WARN"):
            st_idx, st_lbl = 8, ("需增过线盒" if st == "OVER_BEND" else "接近限值")
            rec_spec = "-"
        else:
            st_idx, st_lbl = 7, "合规"
            rec_spec = "-"
        spare_idx = 9 if spare_holes < 0 else 5
        s4.add_row([
            (p.get("id", ""), 13, None), (p.get("sys", "P"), 13, None),
            (f"{p.get('mat', 'SC')}DN{int(float(p.get('dn', 50)))}", 13, None),
            (pcnt, 5, None), (p.get("lay", "FC"), 13, None),
            (f"{float(p.get('el1', -0.1)):+.2f}", 13, None), (slen, 4, None), (tlen, 4, None),
            (int(p.get("bends", 0)), 5, None), (round(float(p.get("max_len", 30.0)), 1), 4, None),
            (int(p.get("cable_cnt", 0)), 5, None), (used_holes, 5, None), (spare_holes, spare_idx, None),
            (round(pct, 4), 6, None), (st_lbl, st_idx, None), (rec_spec, 13, None),
        ])
    if pipes:
        p_end = p_start + len(pipes) - 1
        s4.add_row([
            ("埋管合计", 10, None), (f"{len(pipes)} 段", 10, None),
            ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None),
            (round(tot_p_len, 2), 11, f"SUM(H{p_start}:H{p_end})"),
            ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None), ("", 10, None),
            ("", 10, None), ("", 10, None), ("", 10, None),
        ], height=23.0)

    if equipment:
        s1.add_blank()
        s1.add_section_header(f"电气设备清单 (共 {len(equipment)} 台)", len(h1))
        s1.add_headers(["设备位号", "设备中文名称", "类型", "楼层分区", "安装标高(m)", "进线方式", "端头预留(m)", "宽W(mm)", "深D(mm)"] + [""] * (len(h1) - 9))
        for eq in equipment:
            s1.add_row([
                (eq.get("tag", ""), 13, None),
                (eq.get("name", ""), 0, None),
                (eq.get("eqtype", "AP"), 13, None),
                (eq.get("zone", "1F"), 13, None),
                (f"{float(eq.get('el', 0.0)):+.2f}", 13, None),
                (eq.get("entry", "TOP"), 13, None),
                (round(float(eq.get("reserve", 1.5)), 2), 4, None),
                (int(float(eq.get("w", 500))), 5, None),
                (int(float(eq.get("d", 400))), 5, None),
            ] + [("", 0, None)] * (len(h1) - 9))

    s4.add_blank()
    s4.add_section_header(f"电缆井 / 手孔井清单 (共 {len(wells)} 座)", len(h4))
    s4.add_headers(["井编号", "系统", "井宽W(mm)", "井长L(mm)", "井深H(mm)", "井底标高(m)", "单次盘留(m)", "区域"] + [""] * (len(h4) - 8))
    for w in wells:
        s4.add_row([
            (w.get("id", ""), 13, None), (w.get("sys", "ALL"), 13, None),
            (int(float(w.get("w", 1200))), 5, None), (int(float(w.get("l", 1200))), 5, None),
            (int(float(w.get("h", 1400))), 5, None), (f"{float(w.get('el', -1.2)):+.2f}", 13, None),
            (round(float(w.get("extra", 1.5)), 2), 4, None), (w.get("zone", "OUT"), 13, None),
        ] + [("", 0, None)] * (len(h4) - 8))

    # ------------------------------------------------------------------
    # Sheet 5: 全图工程自检报告
    # ------------------------------------------------------------------
    s5 = _SheetBuilder("全图工程自检报告", ss)
    h5 = ["序号", "级别", "校核类别", "关联对象", "问题描述", "工程修改建议"]
    s5.add_banner("全图 2.5D 拓扑连通性与规范自检报告", subtitle, len(h5))
    s5.add_headers(h5, set_autofilter=True)
    if not issues:
        s5.add_row([
            (1, 5, None), ("通过", 7, None), ("全图综合体检", 13, None), ("全图", 13, None),
            ("全部拓扑连通性、桥架填充率、埋管穿管率、弯头限值与双电源互斥均符合规范要求！", 0, None),
            ("可直接用于施工图出表与采购提料。", 0, None),
        ])
    else:
        for idx, iss in enumerate(issues, 1):
            sev = iss.get("severity", "WARN")
            st_idx = 9 if sev == "ERROR" else (8 if sev == "WARN" else 7)
            sev_cn = "严重" if sev == "ERROR" else ("警告" if sev == "WARN" else "提示")
            s5.add_row([
                (idx, 5, None), (sev_cn, st_idx, None), (iss.get("category", ""), 13, None),
                (iss.get("target", ""), 13, None), (iss.get("message", ""), 0, None),
                (iss.get("advice", ""), 0, None),
            ])

    sheets = [s1, s2, s3, s4, s5]

    # Build OOXML package
    content_types = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>'
        + "".join(
            f'<Override PartName="/xl/worksheets/sheet{i}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
            for i in range(1, len(sheets) + 1)
        )
        + "</Types>"
    )

    root_rels = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        "</Relationships>"
    )

    wb_sheets = "".join(
        f'<sheet name="{xml_escape(sh.name)}" sheetId="{i}" r:id="rId{i}"/>'
        for i, sh in enumerate(sheets, 1)
    )
    workbook_xml = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        f"<sheets>{wb_sheets}</sheets>"
        "</workbook>"
    )

    wb_rels_items = [
        f'<Relationship Id="rId{i}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet{i}.xml"/>'
        for i in range(1, len(sheets) + 1)
    ]
    wb_rels_items.append(
        f'<Relationship Id="rId{len(sheets) + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
    )
    wb_rels_items.append(
        f'<Relationship Id="rId{len(sheets) + 2}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>'
    )
    wb_rels = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        + "".join(wb_rels_items)
        + "</Relationships>"
    )

    # IMPORTANT: render all sheets FIRST so sharedStrings is fully populated before serializing!
    rendered_sheets = [sh.to_xml() for sh in sheets]

    with zipfile.ZipFile(out_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("[Content_Types].xml", content_types.encode("utf-8"))
        zf.writestr("_rels/.rels", root_rels.encode("utf-8"))
        zf.writestr("xl/workbook.xml", workbook_xml.encode("utf-8"))
        zf.writestr("xl/_rels/workbook.xml.rels", wb_rels.encode("utf-8"))
        zf.writestr("xl/styles.xml", _styles_xml().encode("utf-8"))
        zf.writestr("xl/sharedStrings.xml", ss.to_xml().encode("utf-8"))
        for idx, sxml in enumerate(rendered_sheets, 1):
            zf.writestr(f"xl/worksheets/sheet{idx}.xml", sxml.encode("utf-8"))

    return out_path
