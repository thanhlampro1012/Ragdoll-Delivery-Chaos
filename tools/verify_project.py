#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import json, os, re, shutil, subprocess, sys, tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

LUAU_LEX_RE = re.compile(
    r'--\[\[.*?\]\]|\[\[.*?\]\]|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|--[^\n]*',
    flags=re.S,
)

def strip_comments_strings(code: str) -> str:
    def _repl(m: re.Match) -> str:
        tok = m.group(0)
        if tok.startswith('--'):
            return ' '
        return '""'
    return LUAU_LEX_RE.sub(_repl, code)


def has_unclosed_quoted_string(code: str) -> bool:
    stripped = LUAU_LEX_RE.sub(' ', code)
    return ('"' in stripped) or ("'" in stripped)

def strip_comments_only(code: str) -> str:
    def _repl(m: re.Match) -> str:
        tok = m.group(0)
        return " " if tok.startswith("--") else tok
    return LUAU_LEX_RE.sub(_repl, code)


def check_live_readiness(src_sources: dict[str, str], errors: list[str]) -> None:
    mon_src = strip_comments_only(src_sources.get("MonetizationConfig", ""))
    data_src = strip_comments_only(src_sources.get("DataManager", ""))
    if not re.search(r"DEV_FREE_TEST_IN_STUDIO\s*=\s*false\b", mon_src):
        errors.append("[LIVE] MonetizationConfig.DEV_FREE_TEST_IN_STUDIO must be false")

    required_keys = [
        "JetpackSavePass",
        "GoldenRopeVIP",
        "HeavyHelmetPass",
        "TrollBananaPack",
        "InstantCrateShield",
        "HelicopterSkipStage",
    ]
    seen_ids: dict[int, str] = {}
    for key in required_keys:
        m = re.search(rf"\b{key}\s*=\s*\{{[^}}]*?\bId\s*=\s*(\d+)", mon_src, re.S)
        if not m:
            errors.append(f"[LIVE] MonetizationConfig missing numeric Id for '{key}'")
            continue
        val = int(m.group(1))
        if val <= 0:
            errors.append(f"[LIVE] MonetizationConfig.{key}.Id must be > 0 (got {val})")
        elif val in seen_ids:
            errors.append(f"[LIVE] Duplicate Roblox Id {val} shared by '{seen_ids[val]}' and '{key}'")
        else:
            seen_ids[val] = key

    ds_match = re.search(r'DATASTORE_NAME\s*=\s*"([^"]+)"', data_src)
    if not ds_match or ds_match.group(1) == "RagdollDelivery_Data_v1":
        errors.append('[LIVE] DataManager.DATASTORE_NAME must switch off "RagdollDelivery_Data_v1" (e.g. "RagdollDelivery_LIVE_v1")')


def main() -> int:
    live_mode = ("--live" in sys.argv[1:]) or ("--release" in sys.argv[1:])
    errors = []
    for rel in ["default.project.json", "sourcemap.json", ".luaurc", ".vscode/settings.json", ".vscode/tasks.json"]:
        p = os.path.join(ROOT, rel)
        if not os.path.exists(p):
            errors.append(f"Missing config: {rel}")
        else:
            try:
                json.load(open(p, "r", encoding="utf-8"))
            except Exception as e:
                errors.append(f"Invalid JSON {rel}: {e}")
    if not os.path.exists(os.path.join(ROOT, "QA_RELEASE_CHECKLIST.md")):
        errors.append("Missing QA_RELEASE_CHECKLIST.md")

    remotes_code = open(os.path.join(ROOT, "src", "shared", "RemotesInit.luau"), "r", encoding="utf-8").read()
    declared_remotes = set(re.findall(r'"([A-Za-z0-9_]+)"', remotes_code.split("local REMOTE_NAMES")[1].split("}")[0]))

    expr_prefixes = {"=", "return", "(", ",", "{", "or", "and", "not", "+", "-", "*", "/", ".."}
    luau_count = 0
    src_sources: dict[str, str] = {}
    for dirpath, _, filenames in os.walk(os.path.join(ROOT, "src")):
        for fn in sorted(filenames):
            if not fn.endswith(".luau"):
                continue
            luau_count += 1
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, ROOT)
            code = open(full, "r", encoding="utf-8").read()
            mod_name = fn[:-12] if fn.endswith((".server.luau", ".client.luau")) else fn[:-5]
            src_sources[mod_name] = code.replace("\r\n", "\n")
            if not code.startswith("--!strict"):
                errors.append(f"{rel}: Missing --!strict")
            if has_unclosed_quoted_string(code):
                errors.append(f"{rel}: Unclosed string or raw newline inside quotes")
            cleaned = strip_comments_strings(code)
            pairs = {')': '(', ']': '[', '}': '{'}
            stack = []
            for ch in cleaned:
                if ch in '([{':
                    stack.append(ch)
                elif ch in ')]}':
                    if not stack or stack[-1] != pairs[ch]:
                        errors.append(f"{rel}: Unbalanced bracket {ch}")
                        break
                    stack.pop()
            if stack:
                errors.append(f"{rel}: Unclosed brackets {stack}")

            toks = re.findall(r'[A-Za-z_][A-Za-z0-9_]*|::|==|~=|<=|>=|\.\.|[^\s]', cleaned)
            depth, prev = 0, ";"
            for t in toks:
                if prev in (".", ":"):
                    prev = t
                    continue
                if t == "function":
                    depth += 1
                elif t == "if" and prev not in expr_prefixes:
                    depth += 1
                elif t in ("do", "repeat"):
                    depth += 1
                elif t in ("end", "until"):
                    depth -= 1
                    if depth < 0:
                        errors.append(f"{rel}: Extra '{t}'")
                        break
                prev = t
            if depth != 0:
                errors.append(f"{rel}: Unbalanced Luau blocks (depth={depth})")

            for m in re.findall(r'GetEvent\("([A-Za-z0-9_]+)"\)', code):
                if m not in declared_remotes:
                    errors.append(f"{rel}: Undeclared RemoteEvent '{m}'")

            if 'Instance.new("RopeConstraint")' in code or "Instance.new('RopeConstraint')" in code:
                errors.append(f"{rel}: Forbidden physics RopeConstraint detected")
            if re.search(r":\s*any\b", cleaned):
                errors.append(f"{rel}: Forbidden `: any` type annotation found")
            if re.search(r":\s*AwardBadge\s*\(", cleaned):
                errors.append(f"{rel}: Deprecated :AwardBadge() - use :AwardBadgeAsync()")
            if re.search(r":\s*IsFriendsWith\s*\(", cleaned):
                errors.append(f"{rel}: Deprecated :IsFriendsWith() - use :IsFriendsWithAsync()")
            if re.search(r":\s*SetAsync\s*\(", cleaned):
                errors.append(f"{rel}: Forbidden SetAsync() - use UpdateAsync()")

    # Kiem tra cac chot bao mat & vat ly bat buoc (3D Anchor & Network Ownership)
    cargo_src = src_sources.get("CargoAndRopeService", "")
    if "SetNetworkOwner(nil)" not in cargo_src:
        errors.append("CargoAndRopeService: Missing SetNetworkOwner(nil) physics lock")
    if "onValidDeck" not in cargo_src:
        errors.append("CargoAndRopeService: Missing onValidDeck checkpoint anti-exploit guard")

    hazard_src = src_sources.get("HazardDirector", "")
    if "ApplyHazardHit(" not in hazard_src:
        errors.append("HazardDirector: Must use CargoAndRopeService.ApplyHazardHit to avoid double Delta-V damage")
    if "IsDeliveryFinished(" not in hazard_src:
        errors.append("HazardDirector: Must guard Stage 5 boulders/hazards with IsDeliveryFinished()")

    if "DAILY_LOGIN_REWARDS" not in src_sources.get("GameConfig", ""):
        errors.append("GameConfig: Missing DAILY_LOGIN_REWARDS configuration")
    if "ShowQuickCallout(" not in src_sources.get("RagdollManager", ""):
        errors.append("RagdollManager: Missing ShowQuickCallout Co-op handler")
    if "RecordBestRunTime(" not in src_sources.get("DataManager", ""):
        errors.append("DataManager: Missing RecordBestRunTime Speedrun record handler")
    dm_src = src_sources.get("DataManager", "")
    for req_tok in ("SessionLock", "IsReady", "IsLoading", "UpdateAsync", "ProcessedReceipts", "BindToClose"):
        if req_tok not in dm_src:
            errors.append(f"DataManager: Missing required durability guard '{req_tok}'")
    if "crateStuckTimer" not in cargo_src:
        errors.append("CargoAndRopeService: Missing anti-stuck crateStuckTimer recovery guard")
    if "OnboardingGuideBeam" not in src_sources.get("CameraAndRagdollFX", ""):
        errors.append("CameraAndRagdollFX: Missing OnboardingGuideBeam client guide")
    if "MuteSfxBtn" not in src_sources.get("DeliveryHUD", ""):
        errors.append("DeliveryHUD: Missing MuteSfxBtn client audio toggle")
    if "SyncUnlockedCheckpoints(" not in src_sources.get("CourseBuilder", ""):
        errors.append("CourseBuilder: Missing SyncUnlockedCheckpoints 3D feedback handler")
    if "TrollShockwaveRing" not in src_sources.get("RagdollManager", ""):
        errors.append("RagdollManager: Missing TrollShockwaveRing 3D VFX")
    if "CrateShieldBubble" not in cargo_src:
        errors.append("CargoAndRopeService: Missing CrateShieldBubble 3D shield VFX")

    if live_mode:
        check_live_readiness(src_sources, errors)

    # Kiem tra moi handler OnServerEvent deu co kiem tra typeof(...)
    for mod_name, mod_code in src_sources.items():
        for m in re.finditer(r'OnServerEvent:Connect\(function\([^\)]*\)', mod_code):
            snippet = mod_code[m.end():m.end() + 220]
            if "typeof(" not in snippet:
                errors.append(f"{mod_name}: OnServerEvent handler missing typeof(...) validation")

    xml_count = 0
    for fn in os.listdir(ROOT):
        if fn.endswith((".rbxlx", ".rbxmx")):
            xml_count += 1
            try:
                tree = ET.parse(os.path.join(ROOT, fn))
                script_items = sum(
                    1
                    for elem in tree.iter("Item")
                    if elem.attrib.get("class") in ("Script", "LocalScript", "ModuleScript")
                )
                expected = luau_count if fn.endswith(".rbxlx") else luau_count + 1
                if script_items != expected:
                    errors.append(
                        f"Out-of-sync XML {fn}: has {script_items} scripts, expected {expected} (run tools/build_packages.py)"
                    )
                for elem in tree.iter("Item"):
                    if elem.attrib.get("class") not in ("Script", "LocalScript", "ModuleScript"):
                        continue
                    props = elem.find("Properties")
                    if props is None:
                        continue
                    name_el = props.find("string[@name='Name']")
                    src_el = props.find("ProtectedString[@name='Source']")
                    if name_el is None or src_el is None or not name_el.text:
                        continue
                    mod_name = name_el.text
                    if mod_name == "HUONG_DAN_BUNG_GOI":
                        continue
                    xml_src = (src_el.text or "").replace("\r\n", "\n")
                    if mod_name not in src_sources:
                        errors.append(f"Unexpected script '{mod_name}' in {fn}")
                    elif xml_src != src_sources[mod_name]:
                        errors.append(
                            f"Stale source for '{mod_name}' in {fn} (run python tools/build_packages.py)"
                        )
            except Exception as e:
                errors.append(f"Invalid XML {fn}: {e}")

    # Kiem tra sourcemap.json khop du so luong module trong src/
    sm_path = os.path.join(ROOT, "sourcemap.json")
    if os.path.exists(sm_path):
        try:
            sm_data = json.load(open(sm_path, "r", encoding="utf-8"))
            def count_sm_scripts(node: dict) -> int:
                c = 1 if node.get("className") in ("Script", "LocalScript", "ModuleScript") else 0
                for ch in node.get("children", []):
                    c += count_sm_scripts(ch)
                return c
            sm_count = count_sm_scripts(sm_data)
            if sm_count != luau_count:
                errors.append(
                    f"Out-of-sync sourcemap.json: has {sm_count} scripts, expected {luau_count} (run rojo sourcemap)"
                )
        except Exception:
            pass

    if errors:
        print("[VERIFY FAILED]")
        for e in errors:
            print(" -", e)
        return 1

    # External Roblox toolchain checks (Selene, Rojo, luau-lsp)
    env = os.environ.copy()
    env["PATH"] = f"{Path.home() / '.rokit' / 'bin'}{os.pathsep}{env.get('PATH', '')}"

    selene = shutil.which("selene", path=env["PATH"])
    if selene:
        r = subprocess.run([selene, "src"], cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        if r.returncode != 0:
            print(f"[VERIFY FAILED] Selene:\n{r.stdout}\n{r.stderr}")
            return 1
        print("[PASS] Selene lint (0 errors, 0 warnings)")
    elif live_mode:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: selene not found in PATH")
        return 1

    rojo = shutil.which("rojo", path=env["PATH"])
    if rojo:
        with tempfile.TemporaryDirectory() as tmp:
            out_rbxl = Path(tmp) / "check.rbxl"
            r = subprocess.run(
                [rojo, "build", "default.project.json", "-o", str(out_rbxl)],
                cwd=ROOT,
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
            )
            if r.returncode != 0 or not out_rbxl.exists():
                print(f"[VERIFY FAILED] Rojo build:\n{r.stdout}\n{r.stderr}")
                return 1
        print("[PASS] Rojo build verified")
    elif live_mode:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: rojo not found in PATH")
        return 1

    lsp = env.get("LUAU_LSP_BIN")
    if not (lsp and Path(lsp).exists()):
        lsp = shutil.which("luau-lsp", path=env["PATH"])
    defs = env.get("LUAU_DEFS")
    if lsp and defs and Path(defs).exists():
        r = subprocess.run(
            [lsp, "analyze", "--platform=roblox", f"--definitions={defs}", "--sourcemap=sourcemap.json", "src"],
            cwd=ROOT,
            env=env,
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        out = (r.stdout or "") + (r.stderr or "")
        errs = [
            ln
            for ln in out.splitlines()
            if re.search(r"TypeError|SyntaxError|DeprecatedApi|UnknownGlobal|Sourcemap parsing failed", ln)
        ]
        if errs:
            print("[VERIFY FAILED] luau-lsp errors:\n" + "\n".join(errs[:40]))
            return 1
        print("[PASS] Extra: luau-lsp strict type check (0 errors, sourcemap synced)")
    elif live_mode:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: luau-lsp/LUAU_DEFS not found")
        return 1
    else:
        print("[SKIP] Extra: luau-lsp (set LUAU_LSP_BIN & LUAU_DEFS)")

    lune = env.get("LUNE_BIN")
    if not (lune and Path(lune).exists()):
        lune = shutil.which("lune", path=env["PATH"])
    tests_entry = Path(ROOT) / "tests" / "run.luau"
    if lune and tests_entry.exists():
        r = subprocess.run([lune, "run", "tests/run.luau"], cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        if r.returncode != 0:
            print(f"[VERIFY FAILED] Lune layout tests:\n{r.stdout}\n{r.stderr}")
            return 1
        print(f"[PASS] Extra: {(r.stdout or '').strip()}")
    elif live_mode:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: lune not found")
        return 1
    else:
        print("[SKIP] Extra: lune (set LUNE_BIN)")

    if not live_mode:
        mon_code = strip_comments_only(src_sources.get("MonetizationConfig", ""))
        zero_ids = len(re.findall(r"\bId\s*=\s*0\b", mon_code))
        studio_free = bool(re.search(r"DEV_FREE_TEST_IN_STUDIO\s*=\s*true\b", mon_code))
        gc_code = strip_comments_only(src_sources.get("GameConfig", ""))
        ach_block = gc_code.split("GameConfig.ACHIEVEMENTS", 1)[1].split("\n}", 1)[0] if "GameConfig.ACHIEVEMENTS" in gc_code else ""
        badge_zero = len(re.findall(r"\bRobloxBadgeId\s*=\s*0\b", ach_block))
        ds_match = re.search(r'DATASTORE_NAME\s*=\s*"([^"]+)"', dm_src)
        ds_name = ds_match.group(1) if ds_match else "unknown"
        print(
            f"[INFO] Release readiness: {zero_ids} unset monetization Ids, {badge_zero} unset badges, "
            f"DATASTORE_NAME={ds_name}, DEV_FREE_TEST_IN_STUDIO={studio_free}"
        )

    suffix = " + LIVE PRE-FLIGHT OK!" if live_mode else " OK!"
    print(f"[VERIFY PASSED] {luau_count} Luau strict modules, {len(declared_remotes)} RemoteEvents, {xml_count} Roblox XML packages{suffix}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
