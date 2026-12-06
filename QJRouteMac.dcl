// ============================================================================
// QJRouteMac.dcl — macOS AutoCAD 电气桥架、电缆沟、电缆井、埋管与电缆自动敷设面板 (v1.1)
// 配套文件: QJRouteMac.lsp (请放在同一目录或 AutoCAD 支持文件搜索路径中)
// 编码: UTF-8 (无 BOM, LF)
// ============================================================================

qj_tray_dlg : dialog {
  label = "桥架绘制与转换参数设置 (QJTRAY / QJ2TRAY)";
  : boxed_column {
    label = "系统与桥架类型";
    : row {
      : popup_list {
        key = "pop_sys";
        label = "系统类别:";
        edit_width = 18;
      }
      : popup_list {
        key = "pop_ttype";
        label = "桥架类型:";
        edit_width = 18;
      }
    }
    : popup_list {
      key = "pop_preset";
      label = "常用规格预设:";
      edit_width = 36;
    }
  }
  : boxed_column {
    label = "几何尺寸与 2.5D 标高";
    : row {
      : edit_box {
        key = "ed_w";
        label = "桥架宽 W (mm):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_h";
        label = "桥架高 H (mm):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_el1";
        label = "起点标高 EL1 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_el2";
        label = "终点标高 EL2 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_zone";
        label = "楼层/区域 Zone:";
        edit_width = 12;
        edit_limit = 24;
      }
      : toggle {
        key = "tg_label";
        label = "绘制后自动添加侧旁防遮挡标注";
      }
    }
  }
  : row {
    : boxed_radio_row {
      key = "rg_align";
      label = "放线基准";
      : radio_button { key = "rb_al_c"; label = "中心线"; }
      : radio_button { key = "rb_al_l"; label = "左边线"; }
      : radio_button { key = "rb_al_r"; label = "右边线"; }
    }
    : boxed_radio_row {
      key = "rg_bend";
      label = "弯通样式";
      : radio_button { key = "rb_bd_m"; label = "45度斜切"; }
      : radio_button { key = "rb_bd_a"; label = "圆弧弯通"; }
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_trench_dlg : dialog {
  label = "电缆沟绘制与转换参数设置 (QJTRENCH / QJ2TRENCH)";
  : boxed_column {
    label = "系统兼容与常用沟体规格";
    : popup_list {
      key = "pop_sys";
      label = "允许敷设系统:";
      edit_width = 34;
    }
    : popup_list {
      key = "pop_preset";
      label = "常用沟体规格:";
      edit_width = 34;
    }
  }
  : boxed_column {
    label = "沟体尺寸与标高 (可手工修改)";
    : row {
      : edit_box {
        key = "ed_w";
        label = "沟宽 W (mm):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_h";
        label = "沟深 H (mm):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_el1";
        label = "起点沟底 EL1 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_el2";
        label = "终点沟底 EL2 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_tiers";
        label = "支架层数:";
        edit_width = 6;
        edit_limit = 8;
      }
      : edit_box {
        key = "ed_zone";
        label = "区域 Zone:";
        edit_width = 12;
        edit_limit = 24;
      }
    }
    : toggle {
      key = "tg_label";
      label = "绘制后自动添加侧旁防遮挡标注";
    }
  }
  : boxed_radio_row {
    key = "rg_align";
    label = "放线基准";
    : radio_button { key = "rb_al_c"; label = "中心线"; }
    : radio_button { key = "rb_al_l"; label = "左边线"; }
    : radio_button { key = "rb_al_r"; label = "右边线"; }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_well_dlg : dialog {
  label = "电缆井 / 手孔井布置参数设置 (QJWELL)";
  : boxed_column {
    label = "井型预设与编号";
    : popup_list {
      key = "pop_wpreset";
      label = "常用井型预设:";
      edit_width = 36;
    }
    : row {
      : edit_box {
        key = "ed_wid";
        label = "电缆井编号:";
        edit_width = 12;
        edit_limit = 24;
      }
      : popup_list {
        key = "pop_sys";
        label = "允许系统:";
        edit_width = 16;
      }
    }
  }
  : boxed_column {
    label = "井体外形尺寸 (支持自由手动修改)";
    : row {
      : edit_box {
        key = "ed_ww";
        label = "井宽 W (mm):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_wl";
        label = "井长 L (mm):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_wh";
        label = "井深 H (mm):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_el";
        label = "井底标高 EL (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_extra";
        label = "穿井盘留 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_zone";
        label = "区域:";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : text {
      key = "txt_whint";
      label = "提示: 管道/电缆沟接入井外壁即可自动拓扑连通，并计入单次穿井盘留";
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_pipe_dlg : dialog {
  label = "直接绘制埋管与保护管参数设置 (QJPIPE / QJ2PIPE / QJT2P)";
  : boxed_column {
    label = "系统、管材与敷设方式";
    : row {
      : popup_list {
        key = "pop_sys";
        label = "系统类别:";
        edit_width = 18;
      }
      : popup_list {
        key = "pop_mat";
        label = "管材类型:";
        edit_width = 18;
      }
    }
    : row {
      : popup_list {
        key = "pop_dn";
        label = "公称管径 DN:";
        edit_width = 14;
      }
      : edit_box {
        key = "ed_cnt";
        label = "并行管数 N:";
        edit_width = 6;
        edit_limit = 8;
      }
    }
    : popup_list {
      key = "pop_lay";
      label = "敷设方式:";
      edit_width = 36;
    }
  }
  : boxed_column {
    label = "标高、弯曲半径与区域";
    : row {
      : edit_box {
        key = "ed_el1";
        label = "起点标高 EL1 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_el2";
        label = "终点标高 EL2 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_rk";
        label = "弯头半径倍数 (xDN):";
        edit_width = 6;
        edit_limit = 10;
      }
      : edit_box {
        key = "ed_zone";
        label = "楼层/区域 Zone:";
        edit_width = 12;
        edit_limit = 24;
      }
    }
    : toggle {
      key = "tg_label";
      label = "绘制后自动添加侧旁防遮挡标注";
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_eq_dlg : dialog {
  label = "电气设备布置与无损绑定 (QJEQ / QJBIND)";
  : boxed_column {
    label = "设备分类模板 (切换自动匹配专属编号前缀)";
    : popup_list {
      key = "pop_eqtype";
      label = "设备分类:";
      edit_width = 36;
    }
    : row {
      : edit_box {
        key = "ed_tag";
        label = "设备位号 Tag:";
        edit_width = 14;
        edit_limit = 32;
      }
      : edit_box {
        key = "ed_zone";
        label = "楼层/区域:";
        edit_width = 10;
        edit_limit = 20;
      }
    }
    : edit_box {
      key = "ed_name";
      label = "设备名称/描述:";
      edit_width = 32;
      edit_limit = 64;
    }
  }
  : boxed_column {
    label = "标高、进出线与端头预留";
    : row {
      : edit_box {
        key = "ed_el";
        label = "安装标高 EL (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_res";
        label = "单端预留长度 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : boxed_radio_row {
      key = "rg_entry";
      label = "进出线方式";
      : radio_button { key = "rb_en_bot"; label = "下进下出"; }
      : radio_button { key = "rb_en_top"; label = "上进上出"; }
      : radio_button { key = "rb_en_sid"; label = "侧进侧出"; }
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_node_dlg : dialog {
  label = "竖井、标高转换与过线盒节点 (QJNODE)";
  : boxed_column {
    label = "节点类型与拓扑属性";
    : popup_list {
      key = "pop_ntype";
      label = "节点类型:";
      edit_width = 36;
    }
    : row {
      : edit_box {
        key = "ed_portal";
        label = "配对/节点编号:";
        edit_width = 14;
        edit_limit = 32;
      }
      : popup_list {
        key = "pop_sys";
        label = "允许系统:";
        edit_width = 14;
      }
    }
    : row {
      : edit_box {
        key = "ed_el1";
        label = "当前标高 EL1 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_el2";
        label = "转换标高 EL2 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_step";
        label = "层高/阵列步距 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
      : edit_box {
        key = "ed_extra";
        label = "附加盘留长度 (m):";
        edit_width = 8;
        edit_limit = 16;
      }
    }
    : row {
      : edit_box {
        key = "ed_zone";
        label = "当前楼层/区域:";
        edit_width = 12;
        edit_limit = 20;
      }
      : edit_box {
        key = "ed_rep_cnt";
        label = "标准层复倍数 N:";
        edit_width = 6;
        edit_limit = 8;
      }
    }
  }
  : boxed_column {
    label = "高层配电习惯与竖井竖向桥架配置 (仅 RISER)";
    : popup_list {
      key = "pop_feed";
      label = "高层配电模式:";
      edit_width = 36;
    }
    : popup_list {
      key = "pop_vtray";
      label = "竖井竖向桥架:";
      edit_width = 36;
    }
    : row {
      : edit_box {
        key = "ed_vtw";
        label = "竖向宽W(mm):";
        edit_width = 7;
        edit_limit = 12;
      }
      : edit_box {
        key = "ed_vth";
        label = "竖向高H(mm):";
        edit_width = 7;
        edit_limit = 12;
      }
      : edit_box {
        key = "ed_vlen";
        label = "竖向高(m,0=自动):";
        edit_width = 7;
        edit_limit = 12;
      }
    }
    : text {
      key = "txt_hint";
      label = "标准层复用: 设复倍数 N>1 (如10=每3层1箱共30层) 即可按同分区 ZONE 自动算量!";
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_link_dlg : dialog {
  label = "电缆自动敷设参数设置 (QJLINK)";
  : boxed_column {
    label = "起止设备与回路信息";
    : text {
      key = "txt_endpoints";
      label = "起点设备 -> 终点设备";
    }
    : row {
      : edit_box {
        key = "ed_cid";
        label = "电缆编号:";
        edit_width = 14;
        edit_limit = 32;
      }
      : popup_list {
        key = "pop_sys";
        label = "系统类别:";
        edit_width = 16;
      }
    }
  }
  : boxed_column {
    label = "电缆型号规格与外径";
    : popup_list {
      key = "pop_spec";
      label = "国标常用电缆库:";
      edit_width = 36;
    }
    : edit_box {
      key = "ed_spec";
      label = "型号规格 (可手改):";
      edit_width = 34;
      edit_limit = 64;
    }
    : row {
      : edit_box {
        key = "ed_n";
        label = "并联根数 N:";
        edit_width = 5;
        edit_limit = 8;
      }
      : edit_box {
        key = "ed_od";
        label = "单根外径 OD (mm):";
        edit_width = 7;
        edit_limit = 16;
      }
      : button {
        key = "btn_ampacity";
        label = "载流量与智能选型 >>";
      }
    }
  }
  : boxed_column {
    label = "电气负荷计算与载流实时校核";
    : row {
      : popup_list {
        key = "pop_volt";
        label = "电压等级:";
        edit_width = 16;
      }
      : edit_box {
        key = "ed_pe";
        label = "安装功率 Pe(kW):";
        edit_width = 7;
        edit_limit = 12;
      }
    }
    : row {
      : edit_box {
        key = "ed_kx";
        label = "同时系数 Kx:";
        edit_width = 6;
        edit_limit = 10;
      }
      : edit_box {
        key = "ed_pf";
        label = "功率因数 cosφ:";
        edit_width = 6;
        edit_limit = 10;
      }
    }
    : row {
      : popup_list {
        key = "pop_amp_env";
        label = "敷设工况:";
        edit_width = 30;
      }
      : edit_box {
        key = "ed_klay";
        label = "校正系数K:";
        edit_width = 6;
        edit_limit = 10;
      }
    }
    : text {
      key = "txt_elec_calc";
      label = "计算功率 Pc = 0.0 kW | 计算电流 Ic = 0.0 A | 有效载流 Iz' = -";
    }
  }
  : boxed_column {
    label = "敷设选项";
    : toggle {
      key = "tg_via";
      label = "确定后在图上依次点选多个必经节点/桥架/电缆沟 (回车结束选点)";
    }
    : toggle {
      key = "tg_trace";
      label = "敷设完成后立即高亮显示 2.5D 路径";
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_amp_dlg : dialog {
  label = "国标电缆载流量参考与智能选型表 (GB/T 16895.6-2014 / GB/T 31840.1)";
  : row {
    : text {
      key = "txt_amp_ic";
      label = "当前计算电流 Ic = 0.0 A | 敷设系数 K = 0.76";
    }
    : popup_list {
      key = "pop_amp_cat";
      label = "系列筛选:";
      edit_width = 22;
    }
  }
  : list_box {
    key = "lst_amp";
    width = 84;
    height = 16;
    fixed_width_font = true;
  }
  : text {
    key = "txt_amp_note";
    label = "依据: GB/T 16895.6-2014 表B.52.5/B.52.12(XLPE 90℃ 3载流芯)及表B.52.14~20；铝合金 GB/T 31840.1 (×0.78)";
  }
  ok_cancel;
}

qj_set_dlg : dialog {
  label = "QJRouteMac 全局工程参数设置 (QJSET)";
  : boxed_column {
    label = "图纸比例与侧旁防遮挡标注 (1单位 = 1mm)";
    : row {
      : edit_box {
        key = "ed_scale";
        label = "出图比例分母 (如 100):";
        edit_width = 8;
        edit_limit = 12;
      }
      : edit_box {
        key = "ed_txth";
        label = "标注字高 (mm):";
        edit_width = 8;
        edit_limit = 12;
      }
    }
    : row {
      : edit_box {
        key = "ed_laboff";
        label = "标注侧偏倍距 (x字高):";
        edit_width = 8;
        edit_limit = 10;
      }
      : toggle {
        key = "tg_mask";
        label = "启用 MTEXT 背景遮罩置顶";
      }
    }
  }
  : boxed_column {
    label = "拓扑构图容差与自动敷设规则";
    : row {
      : edit_box {
        key = "ed_snap";
        label = "路由吸附容差 (mm):";
        edit_width = 8;
        edit_limit = 12;
      }
      : edit_box {
        key = "ed_attach";
        label = "设备边缘自动上桥阈值 (mm):";
        edit_width = 8;
        edit_limit = 12;
      }
    }
    : row {
      : edit_box {
        key = "ed_wpipe";
        label = "埋管寻路权重系数:";
        edit_width = 8;
        edit_limit = 12;
      }
      : toggle {
        key = "tg_strict";
        label = "严格执行强弱电系统隔离";
      }
    }
    : toggle {
      key = "tg_ortho_drop";
      label = "设备自动上桥/入沟引出段采用正交 L 形走线";
    }
  }
  : boxed_column {
    label = "电缆长度统计口径 (GB 50217)";
    : row {
      : edit_box {
        key = "ed_kwave";
        label = "波形/驰度附加系数:";
        edit_width = 8;
        edit_limit = 12;
      }
      : popup_list {
        key = "pop_round";
        label = "单根长度取整:";
        edit_width = 16;
      }
    }
    : edit_box {
      key = "ed_term_head";
      label = "终端头附加余量 (m/端, 0=已含在设备预留内):";
      edit_width = 8;
      edit_limit = 12;
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}

qj_table_dlg : dialog {
  label = "电缆工程量统计表与数据导出 (QJTABLE)";
  : boxed_radio_column {
    key = "rg_tmode";
    label = "选择生成的 CAD 表格类型";
    : radio_button { key = "rb_tb_det"; label = "逐条电缆敷设清册明细表 (含桥架/沟/管/垂直分段长度)"; }
    : radio_button { key = "rb_tb_sum"; label = "电缆按型号规格汇总表 (采购提料汇总)"; }
    : radio_button { key = "rb_tb_bom"; label = "桥架、电缆沟、电缆井及埋管工程量汇总表"; }
  }
  : boxed_column {
    label = "表格外观与同步导出";
    : edit_box {
      key = "ed_tblh";
      label = "表格文字高度 (mm):";
      edit_width = 8;
      edit_limit = 12;
    }
    : toggle {
      key = "tg_exp_json";
      label = "同时导出 JSON 拓扑快照与 CSV 清单 (供 macOS 面板/Excel 使用)";
    }
  }
  : text { key = "txt_summary"; label = ""; }
  ok_cancel;
}
