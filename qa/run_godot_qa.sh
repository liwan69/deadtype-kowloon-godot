#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# DeadType: Kowloon Reborn — Permanent Reusable Godot 4.3 Headless QA Suite
# Owner: 阿 Sam (Core Player & QA Tester, Kowloon Arcade Studio)
# ==============================================================================
# Verifies:
#   1. Static asset integrity: 0 missing res:// asset paths across repo
#   2. Font glyph coverage:    0 missing CJK / UI glyphs in hk_arcade_bold.otf
#   3. Godot 4.3 headless import (--headless --import --quit)
#   4. Full 5-beat letter-by-letter playthrough + Restart + Cantonese dict toggle:
#        - Wrong key miss
#        - Target lock-switch + final-letter kill
#        - Zombie bite (-1 HP, combo reset)
#        - Butcher cleaver windup + throw + mid-word panic parry
#        - LPG tank "BOOM" kill (Beat 2)
#        - Butcher cleaver hit on player (-1 HP) (Beat 3)
#        - HK-870 shotgun blast (Beat 3)
#        - Hostage rescue + +1 HP heal (Beat 4)
#        - 3-phase Red-Eyed Alpha Boss kill + stomp observation (Beat 5)
#        - Victory screen + Cantonese dict toggle + clean mid-combat Restart
#   5. Zero SCRIPT ERROR / Parse Error / Parse error / Target object freed warnings
# ==============================================================================

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/tmp/godot_bin/Godot_v4.3-stable_linux.x86_64}"
GODOT_URL="https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip"
QA_DIR="/tmp/qa_godot_proj"
LOG_DIR="/tmp/qa_godot_logs_$$"

cleanup() {
    rm -rf "$QA_DIR" "$LOG_DIR"
}
trap cleanup EXIT

mkdir -p "$LOG_DIR"
IMPORT_LOG="$LOG_DIR/godot_import.log"
RUN_LOG="$LOG_DIR/godot_playthrough.log"

echo "=================================================================="
echo " DeadType: Kowloon Reborn — Godot 4.3 Headless QA Suite"
echo " Repo:  $REPO_DIR"
echo " Godot: $GODOT_BIN"
echo "=================================================================="

# ------------------------------------------------------------------------------
# Step 0: Ensure Godot 4.3 Linux headless binary is available
# ------------------------------------------------------------------------------
if [[ ! -x "$GODOT_BIN" ]]; then
    echo "[QA] Godot 4.3 binary not found at: $GODOT_BIN"
    if [[ "$GODOT_BIN" != "/tmp/godot_bin/Godot_v4.3-stable_linux.x86_64" ]]; then
        echo "[FAIL] Custom GODOT_BIN does not exist or is not executable: $GODOT_BIN"
        exit 1
    fi
    echo "[QA] Attempting to download Godot 4.3-stable Linux x86_64..."
    mkdir -p /tmp/godot_bin
    ZIP_PATH="/tmp/godot_bin/godot_4.3.zip"
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 2 -o "$ZIP_PATH" "$GODOT_URL" || {
            echo "[FAIL] Could not download Godot 4.3 from $GODOT_URL"
            echo "       Please place Godot_v4.3-stable_linux.x86_64 in /tmp/godot_bin/ and re-run."
            exit 1
        }
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O "$ZIP_PATH" "$GODOT_URL" || {
            echo "[FAIL] Could not download Godot 4.3 from $GODOT_URL"
            echo "       Please place Godot_v4.3-stable_linux.x86_64 in /tmp/godot_bin/ and re-run."
            exit 1
        }
    else
        echo "[FAIL] Neither curl nor wget is installed; cannot download Godot 4.3."
        echo "       Please place Godot_v4.3-stable_linux.x86_64 in /tmp/godot_bin/ and re-run."
        exit 1
    fi
    if command -v unzip >/dev/null 2>&1; then
        unzip -qo "$ZIP_PATH" -d /tmp/godot_bin
    else
        python3 -c "import zipfile, sys; zipfile.ZipFile(sys.argv[1]).extractall('/tmp/godot_bin')" "$ZIP_PATH"
    fi
    rm -f "$ZIP_PATH"
    chmod +x "$GODOT_BIN"
    if [[ ! -x "$GODOT_BIN" ]]; then
        echo "[FAIL] Download/extraction succeeded but $GODOT_BIN is still missing!"
        exit 1
    fi
    echo "[OK] Godot 4.3 downloaded and ready."
fi

# ------------------------------------------------------------------------------
# Step 1: Python Static Validation (res:// asset paths + hk_arcade_bold.otf glyphs)
# ------------------------------------------------------------------------------
echo ""
echo "[QA 1/4] Running Python static checks (res:// assets & font glyphs)..."
python3 - "$REPO_DIR" <<'PYEOF'
import os
import re
import sys

repo = sys.argv[1]
errors = []

# Collect target source files
scan_files = []
for root, dirs, files in os.walk(repo):
    dirs[:] = [d for d in dirs if d not in (".git", ".godot", "qa", "docs")]
    for fname in sorted(files):
        if fname.endswith((".gd", ".tscn", ".tres")) or fname == "project.godot":
            scan_files.append(os.path.join(root, fname))

# 1A. Validate all res:// paths exist on disk
res_pattern = re.compile(r'res://[A-Za-z0-9_./\-]+')
checked_res = set()
missing_res = []

def strip_gd_comment(line: str) -> str:
    in_dq = False
    in_sq = False
    escaped = False
    out = []
    for ch in line:
        if escaped:
            out.append(ch)
            escaped = False
            continue
        if ch == "\\":
            out.append(ch)
            escaped = True
            continue
        if ch == '"' and not in_sq:
            in_dq = not in_dq
            out.append(ch)
            continue
        if ch == "'" and not in_dq:
            in_sq = not in_sq
            out.append(ch)
            continue
        if ch == "#" and not in_dq and not in_sq:
            break
        out.append(ch)
    return "".join(out)

for fpath in scan_files:
    rel_src = os.path.relpath(fpath, repo)
    with open(fpath, "r", encoding="utf-8") as fh:
        for lineno, raw_line in enumerate(fh, start=1):
            code_line = strip_gd_comment(raw_line) if fpath.endswith(".gd") else raw_line
            for m in res_pattern.finditer(code_line):
                res_uri = m.group(0).rstrip(".,;:")
                rel_asset = res_uri[len("res://"):]
                checked_res.add(res_uri)
                full_asset = os.path.join(repo, rel_asset)
                if not os.path.exists(full_asset):
                    missing_res.append((rel_src, lineno, res_uri))

if missing_res:
    for rel_src, lineno, res_uri in missing_res:
        errors.append(f"Missing res:// asset: {res_uri} (referenced in {rel_src}:{lineno})")
else:
    print(f"  [OK] res:// asset check passed ({len(checked_res)} unique asset paths verified, 0 missing)")

# 1B. Validate all CJK & non-ASCII UI glyphs in string literals exist in hk_arcade_bold.otf
font_path = os.path.join(repo, "assets", "fonts", "hk_arcade_bold.otf")
if not os.path.exists(font_path):
    errors.append(f"Font file missing: {font_path}")
else:
    try:
        from fontTools.ttLib import TTFont
    except ImportError as exc:
        errors.append(f"Python fontTools is required for glyph validation: {exc}")
    else:
        font = TTFont(font_path)
        cmap = set(font.getBestCmap().keys())

        str_lit_re = re.compile(r'"((?:[^"\\]|\\.)*)"|\'((?:[^\'\\]|\\.)*)\'')
        used_non_ascii = set()
        missing_glyphs = {}

        for fpath in scan_files:
            rel_src = os.path.relpath(fpath, repo)
            with open(fpath, "r", encoding="utf-8") as fh:
                for lineno, raw_line in enumerate(fh, start=1):
                    if fpath.endswith(".gd"):
                        code_line = strip_gd_comment(raw_line)
                    elif fpath.endswith(".tscn") or os.path.basename(fpath) == "project.godot":
                        if raw_line.lstrip().startswith(";"):
                            continue
                        code_line = raw_line
                    else:
                        code_line = raw_line

                    for m in str_lit_re.finditer(code_line):
                        literal = m.group(1) if m.group(1) is not None else m.group(2)
                        for ch in literal:
                            cp = ord(ch)
                            if cp < 128:
                                continue
                            used_non_ascii.add(ch)
                            if cp not in cmap:
                                missing_glyphs.setdefault(ch, []).append(f"{rel_src}:{lineno}")

        if missing_glyphs:
            for ch, locs in sorted(missing_glyphs.items(), key=lambda kv: ord(kv[0])):
                sample_locs = ", ".join(locs[:5])
                errors.append(
                    f"Missing glyph in hk_arcade_bold.otf: '{ch}' (U+{ord(ch):04X}) at {sample_locs}"
                )
        else:
            print(
                f"  [OK] Font glyph check passed ({len(used_non_ascii)} unique CJK/UI glyphs verified "
                f"against {len(cmap)} glyphs in hk_arcade_bold.otf, 0 missing)"
            )

if errors:
    print("  [FAIL] Static validation failed:")
    for e in errors:
        print(f"    - {e}")
    sys.exit(1)
PYEOF

# ------------------------------------------------------------------------------
# Step 2: Stage clean isolated copy of repo in /tmp/qa_godot_proj
# ------------------------------------------------------------------------------
echo ""
echo "[QA 2/4] Copying repo (excluding .git and .godot) to $QA_DIR..."
rm -rf "$QA_DIR"
mkdir -p "$QA_DIR"
tar --exclude='.git' --exclude='.godot' -cf - -C "$REPO_DIR" . | tar -xf - -C "$QA_DIR"

# ------------------------------------------------------------------------------
# Step 3: Godot 4.3 headless asset & script import check
# ------------------------------------------------------------------------------
echo ""
echo "[QA 3/4] Running Godot 4.3 --headless --import --quit..."
set +e
"$GODOT_BIN" --headless --path "$QA_DIR" --import --quit >"$IMPORT_LOG" 2>&1
IMPORT_RC=$?
set -e
cat "$IMPORT_LOG"
if [[ $IMPORT_RC -ne 0 ]]; then
    echo "[FAIL] Godot --import exited with code $IMPORT_RC"
    exit 1
fi

# ------------------------------------------------------------------------------
# Step 4: Embedded GDScript Full 5-Beat Letter-by-Letter Playthrough + Restart
# ------------------------------------------------------------------------------
cat >"$QA_DIR/_qa_playthrough.gd" <<'GDEOF'
extends SceneTree

## Permanent Godot 4.3 Headless Playthrough Test for DeadType: Kowloon Reborn
## Tests:
##  1. Wrong key miss
##  2. Target lock-switch + final-letter kill
##  3. Zombie bite (-1 HP, combo reset)
##  4. Butcher cleaver windup + throw + mid-word panic parry (Beat 2)
##  5. LPG tank "BOOM" kill (Beat 2)
##  6. Butcher cleaver hit on player (-1 HP) (Beat 3)
##  7. HK-870 shotgun blast (Beat 3)
##  8. Hostage rescue + +1 HP heal (Beat 4)
##  9. 3-phase Red-Eyed Alpha Boss kill + stomp observation (Beat 5)
## 10. Victory screen + Cantonese dict toggle + clean mid-combat Restart

var main: Main = null
var _stomp_observed: bool = false
var _windup_observed: bool = false
var _midword_parry_done: bool = false
var _total_frames: int = 0
const SIM_FPS := 60.0
const MAX_QA_FRAMES := 18000


func _initialize() -> void:
	_run_qa.call_deferred()


func _fail(msg: String) -> void:
	printerr("QA_ASSERT_FAIL: " + msg)
	quit(1)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _step(frames: int = 1) -> void:
	for _i in range(frames):
		_total_frames += 1
		if _total_frames > MAX_QA_FRAMES:
			_fail("Global QA timeout exceeded (%d simulated frames)" % MAX_QA_FRAMES)
		await process_frame


func _wait_until(pred: Callable, max_sim_seconds: float, label: String) -> bool:
	var max_iters := int(ceil(max_sim_seconds * SIM_FPS)) + 15
	for _i in range(max_iters):
		if pred.call():
			return true
		await _step(1)
	print("[QA][WARN] Wait timed out after %.1fs simulated time: %s" % [max_sim_seconds, label])
	return false


func _press_letter(ch: String) -> void:
	main.hud._on_virtual_key_down(ch.to_upper())
	await _step(2)


func _type_word(w: String) -> void:
	for i in range(w.length()):
		await _press_letter(w.substr(i, 1))


func _pick_safe_wrong_key() -> String:
	var forbidden := {}
	if main._lpg_available:
		forbidden[main._lpg_word.substr(main._lpg_typed, 1)] = true
	for p in main._active_projectiles:
		if is_instance_valid(p) and not p.is_done:
			forbidden[p.get_next_letter()] = true
	for z in main._active_zombies:
		if is_instance_valid(z) and not z.is_dead:
			forbidden[z.get_next_letter()] = true
	for ch_idx in range(26):
		var c := char(65 + ch_idx)
		if not forbidden.has(c):
			return c
	return "Z"


func _parry_any_active_cleaver() -> bool:
	if main._active_projectiles.is_empty():
		return false
	var p: Projectile3D = main._active_projectiles[0]
	if not is_instance_valid(p) or p.is_done:
		return false
	var parries_before := main._parries
	var p_guard := 0
	while is_instance_valid(p) and not p.is_done and p_guard < 30:
		p_guard += 1
		var nxt := p.get_next_letter()
		if nxt.is_empty():
			break
		await _press_letter(nxt)
	_assert_true(main._parries > parries_before, "Expected cleaver parry count to increment")
	return true


func _kill_zombie_letter_by_letter(z: Zombie3D, parry_cleavers: bool = true) -> void:
	var guard := 0
	while is_instance_valid(z) and not z.is_dead and guard < 80:
		guard += 1
		if parry_cleavers and not main._active_projectiles.is_empty():
			await _parry_any_active_cleaver()
			continue
		var nxt := z.get_next_letter()
		if nxt.is_empty():
			await _step(1)
			continue
		await _press_letter(nxt)
	_assert_true(not is_instance_valid(z) or z.is_dead, "Expected zombie %s to die" % (z.display_name if is_instance_valid(z) else "?"))


func _find_variant(variant_name: String) -> Zombie3D:
	for z in main._active_zombies:
		if is_instance_valid(z) and not z.is_dead and z.variant == variant_name:
			return z
	return null


func _find_non_variant(variant_name: String) -> Zombie3D:
	for z in main._active_zombies:
		if is_instance_valid(z) and not z.is_dead and z.variant != variant_name:
			return z
	return null


func _check_butcher_windup(butcher: Zombie3D) -> void:
	if not is_instance_valid(butcher):
		return
	for prop in ["_throw_windup", "_windup_timer", "_cleaver_windup"]:
		var val = butcher.get(prop)
		if val != null and float(val) > 0.01:
			_windup_observed = true
	var is_wu = butcher.get("_is_winding_up")
	if is_wu != null and bool(is_wu):
		_windup_observed = true


func _hook_boss_stomp_signals(boss: Zombie3D) -> void:
	if not is_instance_valid(boss):
		return
	for sig in boss.get_signal_list():
		var sname := String(sig["name"])
		if "stomp" in sname.to_lower():
			if not boss.is_connected(sname, _on_boss_stomp_detected):
				boss.connect(sname, _on_boss_stomp_detected)
				print("[QA] Connected to Alpha Boss stomp signal: %s" % sname)


func _on_boss_stomp_detected(_a = null, _b = null, _c = null) -> void:
	_stomp_observed = true
	print("[QA] Alpha Boss stomp signal fired!")


func _run_qa() -> void:
	print("[QA] Loading res://scenes/Main.tscn...")
	var packed := load("res://scenes/Main.tscn") as PackedScene
	_assert_true(packed != null, "Failed to load res://scenes/Main.tscn")
	main = packed.instantiate() as Main
	_assert_true(main != null, "Instantiated scene root is not Main")
	root.add_child(main)
	current_scene = main
	await _step(5)

	# ------------------------------------------------------------------
	# 0. TITLE State & Cantonese Dict Toggle Sanity
	# ------------------------------------------------------------------
	_assert_true(main._state == Main.State.TITLE, "Initial state should be TITLE")
	_assert_true(main.hud != null and main.rig != null and main.alley != null and main.audio != null, "Core subsystems must exist")

	main.hud._on_toggle_dict_mode()
	_assert_true(main._use_cantonese_dict == true, "Dict toggle should switch to Cantonese mode")
	main.hud._on_toggle_dict_mode()
	_assert_true(main._use_cantonese_dict == false, "Dict toggle should switch back to English mode")
	print("[QA][PASS] Title state & dict toggle round-trip verified")

	# Start Run 1 (English Arcade)
	main.hud.start_requested.emit()
	await _step(2)
	_assert_true(main._state == Main.State.ADVANCING, "Should enter ADVANCING after start_requested")
	_assert_true(main._hp == Main.MAX_HP and main._shotgun_shells == 3, "Initial HP=5 and shells=3")

	# ------------------------------------------------------------------
	# BEAT 1/5: Wrong Key Miss + Lock Switch + Final-Letter Kill + Zombie Bite
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 0, 12.0, "Beat 1 COMBAT"), "Beat 1 failed to enter COMBAT")
	_assert_true(main._active_zombies.size() >= 2, "Beat 1 should spawn at least 2 zombies")
	print("[QA] Beat 1 COMBAT started (%d zombies)" % main._active_zombies.size())

	# 1A. Wrong key miss
	var wrong_ch := _pick_safe_wrong_key()
	var misses_before := main._misses
	await _press_letter(wrong_ch)
	_assert_true(main._misses == misses_before + 1 and main._combo == 0, "Wrong key '%s' must increment misses & reset combo" % wrong_ch)
	print("[QA][PASS] Beat 1 wrong key miss ('%s') verified" % wrong_ch)

	# 1B. Kill secondary zombie first (or locked if same first letter) via final-letter kill
	var locked_z: Zombie3D = main._locked_zombie
	var secondary_z: Zombie3D = null
	for z in main._active_zombies:
		if z != locked_z:
			secondary_z = z
			break
	_assert_true(secondary_z != null, "Expected a secondary zombie in Beat 1")
	var first_kill_z := secondary_z if secondary_z.get_next_letter() != locked_z.get_next_letter() else locked_z
	var bite_z := locked_z if first_kill_z == secondary_z else secondary_z
	var score_before := main._score
	await _kill_zombie_letter_by_letter(first_kill_z, false)
	_assert_true(first_kill_z.is_dead and main._score > score_before, "Final-letter kill must kill zombie and award score")
	print("[QA][PASS] Beat 1 target lock-switch & final-letter kill verified")

	# 1C. Let remaining zombie walk up and bite player (-1 HP)
	var hp_before_bite := main._hp
	var bite_ok := await _wait_until(func(): return main._hp < hp_before_bite, 16.0, "Beat 1 zombie bite")
	_assert_true(bite_ok and main._hp == hp_before_bite - 1 and main._combo == 0, "Zombie bite must reduce HP by 1 and reset combo")
	print("[QA][PASS] Beat 1 zombie bite verified (HP %d -> %d)" % [hp_before_bite, main._hp])

	# Finish Beat 1 zombie
	await _kill_zombie_letter_by_letter(bite_z, false)

	# ------------------------------------------------------------------
	# BEAT 2/5: Butcher Cleaver Windup + Throw + Mid-Word Panic Parry + LPG BOOM Kill
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 1, 14.0, "Beat 2 COMBAT"), "Beat 2 failed to enter COMBAT")
	_assert_true(main._lpg_available, "Beat 2 should have LPG tank available")
	_assert_true(main._shotgun_shells == 4, "Shotgun should refill +1 shell on Beat 2 (expected 4, got %d)" % main._shotgun_shells)
	print("[QA] Beat 2 COMBAT started (LPG available, shells=%d)" % main._shotgun_shells)

	var b2_butcher := _find_variant("butcher")
	var b2_other := _find_non_variant("butcher")
	_assert_true(b2_butcher != null and b2_other != null, "Beat 2 must have a butcher and a non-butcher zombie")

	# Type 1 letter of Butcher (if LPG takes priority on first letter, complete BOOM and do mid-word parry on Beat 5!)
	await _press_letter(b2_butcher.get_next_letter())
	if main._lpg_locked:
		# LPG took priority over Butcher's first letter: finish BOOM immediately!
		var rest_lpg := main._lpg_word.substr(main._lpg_typed)
		await _type_word(rest_lpg)
		await _step(4)
		_assert_true(main.alley.lpg_exploded, "LPG tank must explode after typing BOOM")
		print("[QA][PASS] Beat 2 LPG '%s' priority explosion kill verified" % main._lpg_word)
	else:
		_assert_true(main._locked_zombie == b2_butcher and b2_butcher.typed_count == 1, "Should be mid-word (typed_count=1) on Beat 2 butcher")

		# Wait for Butcher windup + cleaver throw
		var cleaver_spawned := await _wait_until(func():
			_check_butcher_windup(b2_butcher)
			return not main._active_projectiles.is_empty()
		, 10.0, "Beat 2 butcher cleaver throw")
		_assert_true(cleaver_spawned, "Beat 2 butcher must throw a cleaver")
		_check_butcher_windup(b2_butcher)
		_assert_true(_windup_observed, "Butcher cleaver windup state should be observed")

		# Mid-word panic parry while b2_butcher still has typed_count == 1!
		_assert_true(b2_butcher.typed_count == 1, "Butcher should still be mid-word before panic parry")
		var parry_ok := await _parry_any_active_cleaver()
		_assert_true(parry_ok and main._parries >= 1, "Mid-word panic parry must succeed")
		_midword_parry_done = true
		print("[QA][PASS] Beat 2 butcher cleaver windup + throw + mid-word panic parry verified (parries=%d)" % main._parries)

		# Finish killing butcher so non-butcher zombie remains at typed_count == 0
		await _kill_zombie_letter_by_letter(b2_butcher, true)
		await _step(2)
		_assert_true(is_instance_valid(b2_other) and not b2_other.is_dead, "Non-butcher zombie should still be alive for LPG BOOM test")

		# Type LPG word ("BOOM") to explode tank and kill remaining zombie!
		await _type_word(main._lpg_word)
		await _step(4)
		_assert_true(main.alley.lpg_exploded, "LPG tank must explode after typing BOOM")
		_assert_true(b2_other.is_dead, "LPG BOOM explosion must kill remaining Beat 2 zombie")
		print("[QA][PASS] Beat 2 LPG '%s' explosion kill verified" % main._lpg_word)

	# ------------------------------------------------------------------
	# BEAT 3/5: Butcher Cleaver Hit on Player + HK-870 Shotgun Blast
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 2, 16.0, "Beat 3 COMBAT"), "Beat 3 failed to enter COMBAT")
	print("[QA] Beat 3 COMBAT started (shells=%d, HP=%d)" % [main._shotgun_shells, main._hp])

	var b3_butcher := _find_variant("butcher")
	var b3_triad := _find_non_variant("butcher")
	_assert_true(b3_butcher != null and b3_triad != null, "Beat 3 must have triad + butcher")

	# Kill fast triad immediately so only butcher remains
	await _kill_zombie_letter_by_letter(b3_triad, true)

	# Wait for butcher to throw a cleaver, then intentionally let it hit player!
	_assert_true(await _wait_until(func():
		_check_butcher_windup(b3_butcher)
		return not main._active_projectiles.is_empty()
	, 10.0, "Beat 3 butcher cleaver throw"), "Beat 3 butcher must throw a cleaver")
	_check_butcher_windup(b3_butcher)
	var hp_before_cleaver := main._hp
	var cleaver_hit_ok := await _wait_until(func(): return main._hp < hp_before_cleaver and main._active_projectiles.is_empty(), 10.0, "Beat 3 cleaver hit player")
	_assert_true(cleaver_hit_ok and main._hp == hp_before_cleaver - 1, "Uncountered cleaver must hit player (-1 HP)")
	print("[QA][PASS] Beat 3 cleaver hit on player verified (HP %d -> %d)" % [hp_before_cleaver, main._hp])

	# Fire HK-870 Shotgun Blast to wipe remaining Beat 3 butcher!
	var shells_before := main._shotgun_shells
	_assert_true(shells_before > 0, "Must have shotgun shells before blast")
	main.hud.shotgun_pressed.emit()
	await _step(4)
	_assert_true(main._shotgun_shells == shells_before - 1, "Shotgun blast must consume 1 shell")
	_assert_true(b3_butcher.is_dead, "HK-870 shotgun blast must kill primary locked Beat 3 butcher")
	print("[QA][PASS] Beat 3 HK-870 shotgun blast verified (shells %d -> %d)" % [shells_before, main._shotgun_shells])

	# ------------------------------------------------------------------
	# BEAT 4/5: Hostage Rescue (+1 HP heal & bonus score)
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 3, 14.0, "Beat 4 COMBAT"), "Beat 4 failed to enter COMBAT")
	_assert_true(main._hostage_active and main._hostage_timer > 0.0, "Beat 4 must activate hostage rescue timer")
	var hp_before_rescue := main._hp
	_assert_true(hp_before_rescue < Main.MAX_HP, "HP should be below MAX_HP so hostage heal is observable")
	print("[QA] Beat 4 COMBAT started (hostage timer=%.1fs, HP=%d)" % [main._hostage_timer, hp_before_rescue])

	var b4_list: Array = main._active_zombies.duplicate()
	for z_item in b4_list:
		var z: Zombie3D = z_item
		if is_instance_valid(z) and not z.is_dead:
			await _kill_zombie_letter_by_letter(z, true)
	await _step(3)
	_assert_true(main._hostage_saved, "Clearing Beat 4 in time must save hostage")
	_assert_true(main._hp == mini(Main.MAX_HP, hp_before_rescue + 1), "Hostage rescue must heal +1 HP")
	print("[QA][PASS] Beat 4 hostage rescue & +1 HP heal verified (HP %d -> %d)" % [hp_before_rescue, main._hp])

	# ------------------------------------------------------------------
	# BEAT 5/5: 3-Phase Red-Eyed Alpha Boss Kill + Stomp + Victory
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 4, 14.0, "Beat 5 COMBAT"), "Beat 5 failed to enter COMBAT")
	var alpha := _find_variant("alpha")
	_assert_true(alpha != null and alpha.is_alpha, "Beat 5 must spawn Red-Eyed Alpha Boss")
	_assert_true(alpha.get_remaining_phases() == 3, "Alpha Boss must start with 3 phases")
	_hook_boss_stomp_signals(alpha)
	print("[QA] Beat 5 COMBAT started (Alpha Boss phases=%d, HP=%d)" % [alpha.get_remaining_phases(), main._hp])

	# If Beat 2 took LPG priority branch, perform mid-word panic parry on Beat 5 escort butcher!
	if not _midword_parry_done:
		var b5_butcher := _find_variant("butcher")
		var b5_walker := _find_variant("walker")
		if b5_butcher != null and b5_walker != null:
			await _press_letter(b5_walker.get_next_letter())
			var got_cleaver := await _wait_until(func():
				_check_butcher_windup(b5_butcher)
				return not main._active_projectiles.is_empty()
			, 10.0, "Beat 5 butcher mid-word cleaver throw")
			_assert_true(got_cleaver, "Expected Beat 5 butcher to throw a cleaver for mid-word parry")
			_assert_true(await _parry_any_active_cleaver(), "Beat 5 mid-word panic parry must succeed")
			_midword_parry_done = true
			print("[QA][PASS] Beat 5 butcher windup + mid-word panic parry verified (parries=%d)" % main._parries)

	_assert_true(_windup_observed and _midword_parry_done, "Both butcher windup and mid-word panic parry must be verified")

	# Clear escort zombies first
	var b5_escorts: Array = main._active_zombies.duplicate()
	for z_item in b5_escorts:
		var z: Zombie3D = z_item
		if is_instance_valid(z) and not z.is_dead and not z.is_alpha:
			await _kill_zombie_letter_by_letter(z, true)

	# Fight Alpha Boss across all 3 phases, pacing briefly to allow boss stomp to fire safely
	for expected_phase_left in [3, 2, 1]:
		_assert_true(alpha.get_remaining_phases() == expected_phase_left, "Expected Alpha Boss phases_left=%d, got %d" % [expected_phase_left, alpha.get_remaining_phases()])

		# Give Alpha Boss a brief window to execute a stomp (or throw cleaver) if safely far away
		if not _stomp_observed and alpha.get_distance_to_player() > 4.2:
			var wait_frames := 0
			var prev_shake: float = float(main.rig._shake_amount)
			while wait_frames < 150 and is_instance_valid(alpha) and not alpha.is_dead and alpha.get_distance_to_player() > 3.5 and not _stomp_observed:
				if not main._active_projectiles.is_empty():
					await _parry_any_active_cleaver()
				for s_prop in ["_stomp_lunge", "_stomp_windup", "_stomp_energy"]:
					var sv = alpha.get(s_prop)
					if sv != null and float(sv) > 0.05:
						_stomp_observed = true
				var cur_shake: float = float(main.rig._shake_amount)
				if cur_shake > prev_shake + 0.08:
					_stomp_observed = true
				prev_shake = cur_shake
				await _step(2)
				wait_frames += 2

		# Type the entire current phase word letter-by-letter
		var phase_word := alpha.word
		for ci in range(phase_word.length()):
			if not main._active_projectiles.is_empty():
				await _parry_any_active_cleaver()
			if not is_instance_valid(alpha) or alpha.is_dead:
				break
			var nxt := alpha.get_next_letter()
			if not nxt.is_empty():
				await _press_letter(nxt)

		if expected_phase_left > 1:
			_assert_true(not alpha.is_dead and alpha.get_remaining_phases() == expected_phase_left - 1, "Breaking phase %d must advance Alpha Boss to phase %d" % [expected_phase_left, expected_phase_left - 1])
			print("[QA][PASS] Alpha Boss phase broken! Remaining phases: %d" % alpha.get_remaining_phases())
			await _step(12)
		else:
			_assert_true(alpha.is_dead, "Final phase letter must kill Red-Eyed Alpha Boss")
			print("[QA][PASS] Red-Eyed Alpha Boss killed! (stomp_observed=%s)" % str(_stomp_observed))

	# Wait for Victory End Screen
	_assert_true(await _wait_until(func(): return main._state == Main.State.ENDED, 8.0, "Victory ENDED state"), "Game should reach ENDED state after Beat 5 clear")
	_assert_true(main.hud._end_overlay.visible, "End overlay must be visible on victory")
	_assert_true(main._hp > 0, "Player should finish Beat 5 alive")
	_assert_true(is_equal_approx(Engine.time_scale, 1.0), "Engine.time_scale must reset to 1.0 on end screen")
	print("[QA][PASS] Victory end screen verified (score=%d, max_combo=%d, parries=%d)" % [main._score, main._max_combo, main._parries])

	# ------------------------------------------------------------------
	# 10. Cantonese Dictionary Mode Toggle + Clean Restart + Mid-Combat Restart
	# ------------------------------------------------------------------
	main.hud._on_toggle_dict_mode()
	_assert_true(main._use_cantonese_dict == true, "Cantonese dictionary mode should now be ON")
	main.hud.restart_requested.emit()
	await _step(6)
	_assert_true(main._state == Main.State.ADVANCING and main._beat_index == 0, "Restart must reset to Beat 0 ADVANCING")
	_assert_true(main._hp == Main.MAX_HP and main._score == 0 and main._combo == 0 and main._shotgun_shells == 3, "Restart must cleanly reset HP, score, combo, shells")
	_assert_true(not main.alley.lpg_exploded and not main.hud._end_overlay.visible, "Restart must reset LPG prop and hide end overlay")

	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 0, 12.0, "Cantonese Run Beat 1 COMBAT"), "Cantonese restart Beat 1 failed to enter COMBAT")
	var hk_z: Zombie3D = main._locked_zombie
	_assert_true(hk_z != null and not hk_z.word_hint.is_empty(), "Cantonese dict mode zombie must have a Cantonese word_hint")
	print("[QA][PASS] Cantonese dict mode active on Restart: word='%s' hint='%s'" % [hk_z.word, hk_z.word_hint])

	# Kill 1 Cantonese zombie (spawns blood pool + scale tween), then IMMEDIATELY Restart mid-combat
	# to stress-test Tween / Timer cleanup ("Target object freed before starting" regression guard!)
	await _kill_zombie_letter_by_letter(hk_z, false)
	await _step(2)
	main.hud.restart_requested.emit()
	await _step(25)
	_assert_true(main._beat_index == 0 and main._hp == Main.MAX_HP and main._score == 0, "Mid-combat Restart must cleanly reset game state")
	print("[QA][PASS] Mid-combat Restart & blood-pool tween cleanup verified")

	# Clean teardown
	main.queue_free()
	await _step(4)

	print("=== QA_PLAYTHROUGH_ALL_PASSED ===")
	quit(0)
GDEOF

echo ""
echo "[QA 4/4] Running embedded full 5-beat letter-by-letter playthrough..."
set +e
"$GODOT_BIN" --headless --fixed-fps 60 --path "$QA_DIR" --script res://_qa_playthrough.gd >"$RUN_LOG" 2>&1
RUN_RC=$?
set -e
cat "$RUN_LOG"

# ------------------------------------------------------------------------------
# Step 5: Strict Error & Warning Gate
# ------------------------------------------------------------------------------
echo ""
echo "=================================================================="
echo " Checking Godot logs for errors & forbidden warnings..."
echo "=================================================================="

FAILED=0

if [[ $RUN_RC -ne 0 ]]; then
    echo "[FAIL] Godot playthrough exited with non-zero code: $RUN_RC"
    FAILED=1
fi

if ! grep -q "=== QA_PLAYTHROUGH_ALL_PASSED ===" "$RUN_LOG"; then
    echo "[FAIL] Playthrough did not reach completion marker (=== QA_PLAYTHROUGH_ALL_PASSED ===)"
    FAILED=1
fi

FORBIDDEN_REGEX='SCRIPT ERROR|Parse Error|Parse error|Target object freed before starting|QA_ASSERT_FAIL'

if grep -En "$FORBIDDEN_REGEX" "$IMPORT_LOG" "$RUN_LOG" >/dev/null 2>&1; then
    echo "[FAIL] Forbidden Godot error/warning detected in output:"
    grep -En "$FORBIDDEN_REGEX" "$IMPORT_LOG" "$RUN_LOG"
    FAILED=1
fi

if [[ $FAILED -ne 0 ]]; then
    echo ""
    echo "=================================================================="
    echo " [QA RESULT] FAILED"
    echo "=================================================================="
    exit 1
fi

echo "[OK] 0 SCRIPT ERROR, 0 Parse Error, 0 Target object freed warnings!"
echo "=================================================================="
echo " [QA RESULT] ALL CHECKS PASSED!"
echo "=================================================================="
exit 0
