#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Kiem thu toan hoc cac bat bien (invariants) vat ly, dia hinh, kinh te, UI Mobile va bo nho Server."""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GRAVITY = 196.2


def read_text(rel_path: str) -> str:
    return open(os.path.join(ROOT, rel_path), "r", encoding="utf-8").read()


def parse_number(src: str, pattern: str, label: str) -> float:
    m = re.search(pattern, src, re.S)
    if not m:
        raise AssertionError(f"Khong tim thay thong so '{label}' trong ma nguon")
    return float(m.group(1))


def parse_vec3(src: str, pattern: str, label: str) -> tuple[float, float, float]:
    m = re.search(pattern, src, re.S)
    if not m:
        raise AssertionError(f"Khong tim thay Vector3 '{label}' trong ma nguon")
    return float(m.group(1)), float(m.group(2)), float(m.group(3))


def parse_string_list(src: str, var_name: str) -> list[str]:
    m = re.search(rf"{re.escape(var_name)}\s*=\s*\{{([^}}]+)\}}", src, re.S)
    if not m:
        raise AssertionError(f"Khong tim thay danh sach '{var_name}'")
    return re.findall(r'"([A-Za-z0-9_]+)"', m.group(1))


def extract_table_block(src: str, table_name: str) -> str:
    m = re.search(rf"\b{re.escape(table_name)}\s*=\s*\{{", src)
    if not m:
        raise AssertionError(f"Khong tim thay bang '{table_name}'")
    idx = m.end()
    depth = 1
    body_start = idx
    while idx < len(src) and depth > 0:
        ch = src[idx]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        idx += 1
    return src[body_start : idx - 1]


def parse_top_keys_in_table(src: str, table_name: str) -> set[str]:
    body = extract_table_block(src, table_name)
    keys = set()
    brace_depth = 0
    for line in body.splitlines():
        if brace_depth == 0:
            km = re.match(r"^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*\{", line)
            if km:
                keys.add(km.group(1))
        brace_depth += line.count("{") - line.count("}")
    return keys


def test_course_geometry(gc: str, cb: str, errors: list[str]) -> None:
    def get_part_box(part_name: str) -> tuple[tuple[float, float, float], tuple[float, float, float]]:
        m = re.search(
            rf'Name\s*=\s*"{re.escape(part_name)}"[^}}]*?Size\s*=\s*Vector3\.new\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)[^}}]*?Position\s*=\s*Vector3\.new\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)',
            cb,
            re.S,
        )
        if not m:
            raise AssertionError(f"Khong tim thay Part '{part_name}' trong CourseBuilder.luau")
        sz = (float(m.group(1)), float(m.group(2)), float(m.group(3)))
        pos = (float(m.group(4)), float(m.group(5)), float(m.group(6)))
        return sz, pos

    depot_sz, depot_pos = get_part_box("StartDepotPlatform")
    stages = [
        ("Stage1_PlankBridge", *get_part_box("Stage1_PlankBridge")),
        ("Stage2_StoneCauseway", *get_part_box("Stage2_StoneCauseway")),
        ("Stage3_SlipperyIce", *get_part_box("Stage3_SlipperyIce")),
        ("Stage4_SweeperDeck", *get_part_box("Stage4_SweeperDeck")),
        ("Stage5_SummitApproach", *get_part_box("Stage5_SummitApproach")),
    ]

    cp_m = re.search(
        r'Name\s*=\s*"CheckpointPad_"[^}]*?Size\s*=\s*Vector3\.new\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)[^}]*?Position\s*=\s*Vector3\.new\(\s*0\s*,\s*([-\d.]+)\s*,\s*cpZ\s*\)',
        cb,
        re.S,
    )
    if not cp_m:
        errors.append("[GEOM] Khong doc duoc CheckpointPad size/Y trong CourseBuilder.luau")
        return
    cp_size_z = float(cp_m.group(3))
    cp_size_y = float(cp_m.group(2))
    cp_pos_y = float(cp_m.group(4))
    cp_top_y = cp_pos_y + cp_size_y * 0.5
    depot_top_y = depot_pos[1] + depot_sz[1] * 0.5

    if abs(depot_top_y - 0.03) > 0.005 or abs(cp_top_y - 0.03) > 0.005:
        errors.append(f"[GEOM] Z-fighting risk: StartDepot top={depot_top_y:.3f}, CP top={cp_top_y:.3f} (ky vong +0.03)")

    # Kiem tra lien mach khong lo khe vuc tren tat ca moi noi
    depot_min_z = depot_pos[2] - depot_sz[2] * 0.5
    st1_max_z = stages[0][2][2] + stages[0][1][2] * 0.5
    if st1_max_z < depot_min_z:
        errors.append(f"[GEOM] Ho khe giua StartDepot ({depot_min_z}) va Stage1 ({st1_max_z})")

    for idx, (name, sz, pos) in enumerate(stages, start=1):
        top_y = pos[1] + sz[1] * 0.5
        if abs(top_y - 0.0) > 0.005:
            errors.append(f"[GEOM] {name} top Y = {top_y:.3f} != 0.0")
        if abs(top_y - cp_top_y) < 0.01:
            errors.append(f"[GEOM] {name} cung mat phang Y voi CheckpointPad (nguy co Z-fighting)")

    # Kiem tra 7 hang Cau Kinh Vo Chang 3 & kha nang di qua Solo 1 nguoi
    solo_speed = parse_number(gc, r"SoloTargetSpeed\s*=\s*([\d.]+)", "SoloTargetSpeed")
    gb_block = extract_table_block(gc, "GlassBridge")
    crack_dur = parse_number(gb_block, r"CrackDurationSeconds\s*=\s*([\d.]+)", "GlassBridge.CrackDurationSeconds")
    g_rows = int(parse_number(gb_block, r"Rows\s*=\s*(\d+)", "GlassBridge.Rows"))
    g_start_z = parse_number(gb_block, r"StartZ\s*=\s*([-\d.]+)", "GlassBridge.StartZ")
    g_step_z = parse_number(gb_block, r"RowSpacingZ\s*=\s*([\d.]+)", "GlassBridge.RowSpacingZ")
    _, _, g_tile_z = parse_vec3(
        gb_block,
        r"TileSize\s*=\s*Vector3\.new\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)\s*\)",
        "GlassBridge.TileSize",
    )

    solo_reach = solo_speed * crack_dur
    if solo_reach <= g_tile_z + 2.0:
        errors.append(f"[GLASS] Solo chi di duoc {solo_reach:.2f} studs < chieu dai o kinh {g_tile_z:.2f} + 2.0")

    ice_min_z = stages[2][2][2] - stages[2][1][2] * 0.5
    row1_max_z = g_start_z + g_tile_z * 0.5
    row_last_min_z = (g_start_z - (g_rows - 1) * g_step_z) - g_tile_z * 0.5
    cp3_max_z = -900.0 + cp_size_z * 0.5
    if abs(row1_max_z - ice_min_z) > 0.35:
        errors.append(f"[GLASS] Khe noi giua San Bang ({ice_min_z}) va hang kinh 1 ({row1_max_z}) qua rong")
    if row_last_min_z > cp3_max_z:
        errors.append(f"[GLASS] Hang kinh cuoi ({row_last_min_z}) khong cham toi dao Checkpoint 300M ({cp3_max_z})")


def test_hazards_and_bouncepads(gc: str, hd: str, errors: list[str]) -> None:
    # Kiem tra vung Gio Deo khong de len bat ky dao Checkpoint an toan nao
    wind_bounds = re.findall(r"z\s*<\s*([-\d.]+)\s+and\s+z\s*>\s*([-\d.]+)", hd)
    if len(wind_bounds) < 2:
        errors.append("[WIND] Khong doc duoc 2 vung isInWindZone trong HazardDirector.luau")
    else:
        for cp_idx in range(1, 6):
            cp_z = -cp_idx * 300.0
            pad_min, pad_max = cp_z - 17.0, cp_z + 17.0
            for hi_s, lo_s in wind_bounds:
                hi, lo = float(hi_s), float(lo_s)
                if not (lo >= pad_max or hi <= pad_min):
                    errors.append(f"[WIND] Vung gio ({lo}..{hi}) trung len dao an toan Checkpoint {cp_idx * 100}M ({pad_min}..{pad_max})")

    # Kiem tra Da Tang Lan Chang 5 khong chen vao dao 400M (-1217) hay dao Dich 500M (-1483)
    rb_block = extract_table_block(gc, "RollingBoulder")
    b_start = parse_number(rb_block, r"StartZ\s*=\s*([-\d.]+)", "RollingBoulder.StartZ")
    b_end = parse_number(rb_block, r"EndZ\s*=\s*([-\d.]+)", "RollingBoulder.EndZ")
    b_spd = parse_number(rb_block, r"RollSpeedStudsPerSec\s*=\s*([\d.]+)", "RollingBoulder.Speed")
    b_life = parse_number(rb_block, r"LifetimeSeconds\s*=\s*([\d.]+)", "RollingBoulder.Lifetime")
    if b_start <= -1483.0 or b_end >= -1217.0:
        errors.append(f"[BOULDER] Pham vi Da Lan ({b_start} -> {b_end}) cham dao an toan 400M/500M")
    travel_time = abs(b_end - b_start) / b_spd
    if travel_time >= b_life:
        errors.append(f"[BOULDER] Thoi gian lan ({travel_time:.2f}s) >= Debris Lifetime ({b_life}s)")

    # Kiem tra quy dao vat ly Dem Bat Lo xo (BouncePads)
    bp_block = extract_table_block(gc, "BouncePads")
    up_v = parse_number(bp_block, r"UpwardVelocity\s*=\s*([\d.]+)", "BouncePads.UpwardVelocity")
    fwd_v = parse_number(bp_block, r"ForwardVelocity\s*=\s*([-\d.]+)", "BouncePads.ForwardVelocity")
    pad_top_y = 0.9
    apex_y = pad_top_y + (up_v * up_v) / (2.0 * GRAVITY)
    flight_t = (2.0 * up_v) / GRAVITY
    travel_z = abs(fwd_v) * flight_t
    if apex_y <= 8.5 or apex_y >= 15.8:
        errors.append(f"[BOUNCE] Dinh nhay BouncePad = {apex_y:.2f} studs (can trong khoang 8.5..15.8 de qua Bua ma khong dung khung)")
    if travel_z < 16.0 or travel_z > 35.0:
        errors.append(f"[BOUNCE] Tam bay ngang BouncePad = {travel_z:.2f} studs nam ngoai khoang an toan 16..35")

    # Kiem tra diem dap BouncePad vuot qua dung Bua #2 (-407) va Thanh Quet #2 (-1007)
    bp_s2_z = parse_number(bp_block, r'BouncePad_Stage2[^}]*?Vector3\.new\([^,]+,\s*[^,]+,\s*([-\d.]+)\)', "BouncePad_Stage2.Z")
    bp_s4_z = parse_number(bp_block, r'BouncePad_Stage4[^}]*?Vector3\.new\([^,]+,\s*[^,]+,\s*([-\d.]+)\)', "BouncePad_Stage4.Z")
    if (bp_s2_z - travel_z) >= -407.0:
        errors.append(f"[BOUNCE] BouncePad_Stage2 dap tai Z={bp_s2_z - travel_z:.1f} chua vuot qua Bua #2 (-407)")
    if (bp_s4_z - travel_z) >= -1007.0:
        errors.append(f"[BOUNCE] BouncePad_Stage4 dap tai Z={bp_s4_z - travel_z:.1f} chua vuot qua Thanh Quet #2 (-1007)")


def test_rescue_antifarm(cb: str, cs: str, errors: list[str]) -> None:
    depot_thresh = parse_number(cs, r"if z >= -11 then\s+return\s+([\d.]+)", "DepotEdgeThresholdX")
    cp_thresh = parse_number(cs, r"if math\.abs\(z - cpZ\) <= 17 then\s+return\s+([\d.]+)", "CheckpointEdgeThresholdX")
    board_x = abs(parse_number(cb, r"local boardPos\s*=\s*Vector3\.new\(\s*([-\d.]+)", "DepotLeaderboardBoard.X"))
    storm_x = abs(parse_number(cb, r'Name\s*=\s*"StormModeConsole"[^}]*?Position\s*=\s*Vector3\.new\(\s*([-\d.]+)', "StormModeConsole.X"))
    cargo_x = abs(parse_number(cb, r'Name\s*=\s*"CargoSelectorConsole"[^}]*?Position\s*=\s*Vector3\.new\(\s*([-\d.]+)', "CargoSelectorConsole.X"))

    for label, cx in (("DepotLeaderboardBoard", board_x), ("StormModeConsole", storm_x), ("CargoSelectorConsole", cargo_x)):
        if cx >= depot_thresh:
            errors.append(f"[RESCUE] {label} (|X|={cx}) >= nguong mep Depot ({depot_thresh}) -> nguy co farm cuu ho tai Tram 0M!")
    if depot_thresh >= 22.0 or cp_thresh >= 17.0:
        errors.append(f"[RESCUE] Nguong mep Depot ({depot_thresh}) / CP ({cp_thresh}) vuot qua nua chieu rong san")


def test_config_integrity(gc: str, errors: list[str]) -> None:
    pairs = [
        ("GameConfig.RUN_MODIFIER_ORDER", "GameConfig.RUN_MODIFIERS"),
        ("GameConfig.ROPE_SKIN_ORDER", "GameConfig.ROPE_SKINS"),
        ("GameConfig.CARRIER_TRAIL_ORDER", "GameConfig.CARRIER_TRAILS"),
        ("GameConfig.DAILY_QUEST_ORDER", "GameConfig.DAILY_QUESTS"),
        ("GameConfig.ACHIEVEMENT_ORDER", "GameConfig.ACHIEVEMENTS"),
        ("GameConfig.CALLOUT_ORDER", "GameConfig.CALLOUTS"),
        ("GameConfig.GRAPHICS_TIER_ORDER", "GameConfig.GRAPHICS_TIERS"),
    ]
    for order_var, map_var in pairs:
        order_list = parse_string_list(gc, order_var)
        map_keys = parse_top_keys_in_table(gc, map_var)
        if set(order_list) != map_keys or len(order_list) != len(map_keys):
            errors.append(f"[CONFIG] Lechkhoa giua {order_var} ({order_list}) va {map_var} ({sorted(map_keys)})")

    login_pairs = re.findall(r"\{\s*Day\s*=\s*(\d+)\s*,\s*Coins\s*=\s*(\d+)", gc)
    login_days = [int(d) for d, _ in login_pairs]
    login_coins = [int(c) for _, c in login_pairs]
    if login_days != [1, 2, 3, 4, 5, 6, 7]:
        errors.append(f"[CONFIG] DAILY_LOGIN_REWARDS phai du 7 ngay 1..7 (hien co: {login_days})")
    if any(c <= 0 for c in login_coins) or login_coins != sorted(login_coins):
        errors.append(f"[CONFIG] DAILY_LOGIN_REWARDS Coins phai duong va tang dan ({login_coins})")

    cargo_block = extract_table_block(gc, "CARGO_TYPES")
    cargo_ids = re.findall(r'Id\s*=\s*"([A-Za-z0-9_]+)"', cargo_block)
    cargo_pitches = [float(p) for p in re.findall(r"ImpactPitch\s*=\s*([\d.]+)", cargo_block)]
    if len(cargo_ids) < 5 or len(cargo_ids) != len(cargo_pitches) or any(p <= 0 for p in cargo_pitches):
        errors.append(f"[CONFIG] CARGO_TYPES thieu hoac sai ImpactPitch ({len(cargo_ids)} loai)")

    rank_mins = [int(x) for x in re.findall(r"MinDeliveries\s*=\s*(\d+)", extract_table_block(gc, "CARRIER_RANKS"))]
    if not rank_mins or rank_mins != sorted(rank_mins, reverse=True) or rank_mins[-1] != 0:
        errors.append(f"[CONFIG] CARRIER_RANKS phai giam dan va ket thuc bang 0 (hien co: {rank_mins})")


def test_server_memory_cleanup(errors: list[str]) -> None:
    server_dir = os.path.join(ROOT, "src", "server")
    for fn in sorted(os.listdir(server_dir)):
        if not fn.endswith(".luau"):
            continue
        code = open(os.path.join(server_dir, fn), "r", encoding="utf-8").read()
        # Tim cac bang trang thai module-level kieu `local foo: { [Player]: ... } = {}`
        maps = re.findall(r"^local\s+([A-Za-z_][A-Za-z0-9_]*)\s*:\s*\{\s*\[Player\]", code, re.M)
        if not maps:
            continue
        # Tim dinh nghia ham CleanupPlayer cua module hoac handler PlayerRemoving
        m_clean = re.search(r"function\s+[A-Za-z0-9_]+\.CleanupPlayer\(", code)
        cleanup_idx = m_clean.start() if m_clean else code.find("PlayerRemoving:Connect(")
        if cleanup_idx == -1:
            errors.append(f"[MEM] {fn} co bang [Player] {maps} nhung khong co CleanupPlayer/PlayerRemoving")
            continue
        tail = code[cleanup_idx:]
        for tbl in maps:
            direct_clear = re.search(rf"\b{re.escape(tbl)}\[player\]\s*=\s*nil\b", tail)
            # Chap nhan helper don dep chuyen biet (DetachPlayer / cleanupRescuePrompt)
            helper_ok = (
                (tbl == "activeTethers" and "DetachPlayer(player)" in tail)
                or (tbl == "rescuePrompts" and "cleanupRescuePrompt(player)" in tail)
            )
            if not direct_clear and not helper_ok:
                errors.append(f"[MEM] {fn}: Bang trang thai '{tbl}' khong duoc don = nil trong CleanupPlayer/PlayerRemoving!")


def test_hud_zindex_and_mobile_width(hud: str, mon: str, errors: list[str]) -> None:
    pin_z = int(parse_number(hud, r"cratePin\.ZIndex\s*=\s*(\d+)", "cratePin.ZIndex"))
    player_pin_z = int(parse_number(hud, r"playerPin\.ZIndex\s*=\s*(\d+)", "playerPin.ZIndex"))
    max_track_z = max(pin_z, player_pin_z)
    for modal in ("shopModal", "questModal", "summaryCard", "onboardingCard"):
        mz = int(parse_number(hud, rf"{modal}\.ZIndex\s*=\s*(\d+)", f"{modal}.ZIndex"))
        if mz <= max_track_z:
            errors.append(f"[HUD] {modal}.ZIndex ({mz}) <= max Mini-Map ZIndex ({max_track_z}) -> bi cham Mini-Map de len!")

    bottom_w = int(parse_number(hud, r"bottomRow\.Size\s*=\s*UDim2\.fromOffset\(\s*(\d+)", "bottomRow.Width"))
    util_w = int(parse_number(hud, r"utilityRow\.Size\s*=\s*UDim2\.fromOffset\(\s*(\d+)", "utilityRow.Width"))
    if bottom_w > 420 or util_w > 420:
        errors.append(f"[HUD] Vung nut day Mobile ({bottom_w} / {util_w}px) vuot qua 420px an toan!")
    if bottom_w != util_w:
        errors.append(f"[HUD] utilityRow ({util_w}px) khong khop chieu rong bottomRow ({bottom_w}px)")

    for sync_field in (
        "DeliveriesCompleted",
        "BestMeters",
        "BestRunSeconds",
        "DailyLoginCanClaim",
        "UnlockedAchievements",
        "HasLuckyCharm",
        "UnlockedTrails",
        "EquippedTrail",
    ):
        if f"{sync_field} =" not in mon:
            errors.append(f"[SYNC] MonetizationService.SyncPerks thieu truong '{sync_field}' cho DeliveryHUD")


def test_production_hardening(gc: str, loc: str, cb: str, dm: str, ms: str, rm: str, hd: str, hud: str, fx: str, errors: list[str]) -> None:
    # 1. DataManager phai dung UpdateAsync thay vi SetAsync de chong ghi de mat tien trinh khi rejoin
    if "storeRef:UpdateAsync(" not in dm:
        errors.append("[DATA] DataManager.SavePlayer chua dung UpdateAsync an toan!")
    if "storeRef:SetAsync(" in dm:
        errors.append("[DATA] DataManager van con dung SetAsync de ghi de mu!")

    # 2. Main.server phai dat RespawnTime nhanh (1.5..4.0s) va KHONG goi SavePlayer dong bo trong Heartbeat
    respawn_t = parse_number(ms, r"Players\.RespawnTime\s*=\s*([\d.]+)", "Players.RespawnTime")
    if respawn_t < 1.5 or respawn_t > 4.0:
        errors.append(f"[SERVER] Players.RespawnTime = {respawn_t}s nam ngoai khoang muot 1.5..4.0s")
    hb_idx = ms.find("RunService.Heartbeat:Connect(")
    if hb_idx == -1:
        errors.append("[SERVER] Khong tim thay vong lap RunService.Heartbeat trong Main.server.luau")
    elif "DataManager.SavePlayer(" in ms[hb_idx:]:
        errors.append("[SERVER] Main.server goi DataManager.SavePlayer dong bo trong Heartbeat (gay tre HUD 500M)!")

    # 3. Hau canh nui 3D phai nam ngoai hanh lang cau (distX >= 80, bien may duoi FallVoidY = -36) va khong va cham
    scenery_idx = cb.find("local function buildMountainScenery(")
    if scenery_idx == -1:
        errors.append("[SCENERY] Thieu ham buildMountainScenery trong CourseBuilder.luau")
    else:
        scenery_end = cb.find("\n-- Dựng Trụ Bật / Tắt", scenery_idx)
        scenery_src = cb[scenery_idx : scenery_end if scenery_end != -1 else scenery_idx + 4500]
        dist_base = parse_number(scenery_src, r"local distX\s*=\s*(\d+)", "MountainScenery.distX")
        if dist_base < 80:
            errors.append(f"[SCENERY] MountainScenery distX ({dist_base}) < 80 -> nguy co cham mat cau!")
        if "w.CanCollide = false" not in scenery_src or "w.CastShadow = false" not in scenery_src:
            errors.append("[SCENERY] MountainScenery thieu CanCollide=false hoac CastShadow=false (ton FPS Mobile)")
        mist_y = parse_number(scenery_src, r"ValleyMistDeck_[^}]+?Vector3\.new\(\s*0\s*,\s*([-\d.]+)", "ValleyMistDeck.Y")
        if mist_y >= -45.0:
            errors.append(f"[SCENERY] ValleyMistDeck Y={mist_y} qua cao (phai < -45 duoi FallVoidY=-36)")

    # 4. Am thanh gio nen & nhac nen BGM phai dong bo voi nut 3 che do LOA/SFX/TAT
    if "AmbientMountainWind" not in hud or "DeliveryBackgroundMusic" not in hud or "refreshAmbientWind()" not in hud:
        errors.append("[AUDIO] DeliveryHUD thieu AmbientMountainWind / DeliveryBackgroundMusic hoac chua noi refreshAmbientWind")

    # 5. Jetpack [Q] phai co keo ngang thong minh ve tim cau & Cau Kinh phai kiem tra hum.Health > 0
    if "lateralRecoverX" not in rm:
        errors.append("[JETPACK] RagdollManager.TryUseJetpack thieu luc keo ngang lateralRecoverX ve tim cau!")
    gb_idx = hd.find("local function stepGlassBridgeTiles(")
    if gb_idx == -1 or "hum.Health > 0" not in hd[gb_idx : gb_idx + 1200]:
        errors.append("[GLASS] HazardDirector.stepGlassBridgeTiles thieu kiem tra hum.Health > 0 (xac chet lam vo kinh!)")

    # 6. Kien truc 3D Update 1.3 (Kho hang 0M, Cup 500M), Vet Chay 3D & Bien The LowGravity khong dung tran cong Bua
    if "DepotWarehouseBeam" not in cb or "SummitGoldenTrophy" not in cb:
        errors.append("[3D] CourseBuilder thieu cong Kho Hang 0M hoac Buc Cup Vang 500M!")
    if "function RagdollManager.RefreshCarrierTrail(" not in rm:
        errors.append("[TRAIL] RagdollManager thieu RefreshCarrierTrail!")
    if "ComputeCoinMultiplier(" not in dm:
        errors.append("[ECONOMY] DataManager thieu ComputeCoinMultiplier cho LuckyCharm/VIP!")
    mod_block = extract_table_block(gc, "RUN_MODIFIERS")
    low_g_block = extract_table_block(mod_block, "LowGravity")
    low_g = parse_number(low_g_block, r"Gravity\s*=\s*([\d.]+)", "LowGravity.Gravity")
    bp_up = parse_number(extract_table_block(gc, "BouncePads"), r"UpwardVelocity\s*=\s*([\d.]+)", "BouncePads.UpwardVelocity")
    low_g_apex = 0.9 + (bp_up * bp_up) / (2.0 * low_g)
    if low_g_apex >= 16.2:
        errors.append(f"[MODIFIER] BouncePad duoi LowGravity={low_g} dat dinh {low_g_apex:.2f} >= 16.2 (dung xa Bua Y=17)!")

    # 7. Do hoa 3 cap bac (THAP / VUA / CAO): cap Low phai tat het hieu ung nang & Client phai dong bo AtmosphereRevision
    gfx_block = extract_table_block(gc, "GRAPHICS_TIERS")
    low_gfx = extract_table_block(gfx_block, "Low")
    for flag in ("GlobalShadows = false", "EnableBloom = false", "EnableDOF = false", "EnableClouds = false", "ShowHighDetailParts = false"):
        if flag not in low_gfx:
            errors.append(f"[GRAPHICS] Cap THAP (Low) phai bat buoc co '{flag}' de giu 60 FPS may yeu!")
    if "AtmosphereRevision" not in cb or "AtmosphereRevision" not in fx:
        errors.append("[GRAPHICS] Thieu dong bo AtmosphereRevision giua CourseBuilder va CameraAndRagdollFX!")
    if "GraphicsTierBtn" not in hud or "cycleGraphicsTier" not in hud:
        errors.append("[GRAPHICS] DeliveryHUD thieu nut doi 3 cap bac do hoa GraphicsTierBtn!")

    # 8. Song ngu Quoc te (EN mac dinh Global + VI tu nhan dien + nut doi nong EN/VI)
    for fn_name in ("GetPlayerLang", "GetClientLang", "SendBanner", "BroadcastBanner"):
        if f"function Locale.{fn_name}(" not in loc:
            errors.append(f"[I18N] Locale.luau thieu ham '{fn_name}' cho da ngon ngu Global!")
    if "LanguageToggleBtn" not in hud or "applyStaticLocalization()" not in hud:
        errors.append("[I18N] DeliveryHUD thieu nut chuyen ngon ngu LanguageToggleBtn hoac applyStaticLocalization!")
    if '"SetLang_en"' not in ms or '"SetLang_vi"' not in ms:
        errors.append("[I18N] Main.server thieu dong bo ngon ngu SetLang_en / SetLang_vi!")
    if 'c.Name = "Coins"' not in dm or 'WaitForChild("Coins"' not in hud:
        errors.append("[I18N] DataManager va DeliveryHUD chua dong bo ten leaderstats Quoc te 'Coins'!")
    for legacy_vi in ("BẢNG VINH DANH", "TRẠM LƯU ", "ĐỔI KIỆN HÀNG"):
        if legacy_vi in cb:
            errors.append(f"[I18N] CourseBuilder.luau con sot nhan 3D tieng Viet cung '{legacy_vi}'!")
    leaked_hud_defaults = re.findall(r'^\s*[A-Za-z0-9_.]+\.Text\s*=\s*"[^"\n]*[À-ỹ][^"\n]*"\s*$', hud, re.M)
    if leaked_hud_defaults:
        errors.append(f"[I18N] DeliveryHUD con {len(leaked_hud_defaults)} nhan .Text mac dinh tieng Viet chua boc L(en, vi)!")


def main() -> int:
    errors: list[str] = []
    gc = read_text("src/shared/GameConfig.luau")
    loc = read_text("src/shared/Locale.luau")
    cb = read_text("src/server/CourseBuilder.luau")
    cs = read_text("src/server/CargoAndRopeService.luau")
    hd = read_text("src/server/HazardDirector.luau")
    dm = read_text("src/server/DataManager.luau")
    ms = read_text("src/server/Main.server.luau")
    rm = read_text("src/server/RagdollManager.luau")
    mon = read_text("src/server/MonetizationService.luau")
    hud = read_text("src/client/DeliveryHUD.client.luau")
    fx = read_text("src/client/CameraAndRagdollFX.client.luau")

    for test_fn, args in (
        (test_course_geometry, (gc, cb, errors)),
        (test_hazards_and_bouncepads, (gc, hd, errors)),
        (test_rescue_antifarm, (cb, cs, errors)),
        (test_config_integrity, (gc, errors)),
        (test_server_memory_cleanup, (errors,)),
        (test_hud_zindex_and_mobile_width, (hud, mon, errors)),
        (test_production_hardening, (gc, loc, cb, dm, ms, rm, hd, hud, fx, errors)),
    ):
        try:
            test_fn(*args)
        except AssertionError as e:
            errors.append(f"[ASSERT] {e}")

    if errors:
        print("[INVARIANTS FAILED]")
        for e in errors:
            print(" -", e)
        return 1
    print("[INVARIANTS PASSED] 7/7 nhom bat bien (Dia hinh, Quy dao, Chong Farm, Config, Bo nho, HUD Mobile, Production) dat 100%!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
