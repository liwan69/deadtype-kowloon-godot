#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# DeadType: Kowloon Reborn v5.0 — Permanent Reusable Godot 4.3 Headless QA Suite
# Owner: 阿 Sam (Core Player & QA Tester, Kowloon Arcade Studio)
# ==============================================================================
# Verifies:
#   1. Static asset integrity: 0 missing res:// asset paths across repo
#   2. Font glyph coverage:    0 missing CJK / UI glyphs in hk_arcade_bold.otf
#   3. Godot 4.3 headless import (--headless --import --quit)
#   4. Full v5.0 8-Beat letter-by-letter playthrough + delayed reinforcements + Restart:
#        - Dynamic 8-beat campaign check (Main.BEATS.size() == 8)
#        - Delayed mid-wave reinforcements (_pending_spawns, drop_roof / side_ambush)
#        - Beat 1: Wrong key miss + lock-switch final-letter kill + zombie bite (-1 HP)
#        - Beat 2: Butcher cleaver windup + mid-word panic parry + 1st LPG "BOOM" kill
#        - Beat 3: 金龍冰室 Crawler side ambush verification
#        - Beat 4: 90° Sauna turn + Butcher cleaver hit on player (-1 HP)
#        - Beat 5: Hostage rescue + +1 HP heal
#        - Beat 6: Riot 2-phase armored shield break + HK-870 shotgun blast
#        - Beat 7: Relocated 2nd LPG "BOOM" explosion + multi-wave reinforcements
#        - Beat 8: 3-phase Red-Eyed Alpha Boss kill + stomp + Victory screen
#        - Cantonese dict toggle + clean Restart + mid-combat blood-pool Tween Restart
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
echo " DeadType: Kowloon Reborn v5.0 — Godot 4.3 Headless QA Suite"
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
# Step 4: Embedded GDScript Full v5.0 8-Beat Letter-by-Letter Playthrough + Restart
# ------------------------------------------------------------------------------
cat >"$QA_DIR/_qa_playthrough.gd" <<'GDEOF'
extends SceneTree

## Permanent Godot 4.3 Headless v5.0 8-Beat Playthrough Test for DeadType: Kowloon Reborn
## Tests ALL 8 Beats dynamically (main.BEATS.size() == 8):
##   Beat 1 (idx=0): Wrong key miss + lock-switch final-letter kill + zombie bite (-1 HP)
##   Beat 2 (idx=1): Butcher cleaver windup + mid-word panic parry + 1st LPG "BOOM" kill
##   Beat 3 (idx=2): 金龍冰室 Crawler side ambush + delayed reinforcements
##   Beat 4 (idx=3): 90° Sauna turn + Butcher cleaver hit on player (-1 HP)
##   Beat 5 (idx=4): Hostage Rescue (+1 HP heal) + reinforcements
##   Beat 6 (idx=5): Riot 2-phase armored shield break + HK-870 shotgun blast
##   Beat 7 (idx=6): 2nd LPG "BOOM" (relocate_lpg) + multi-wave reinforcements
##   Beat 8 (idx=7): 3-phase Red-Eyed Alpha Boss kill + stomp + Victory screen
##   Post-Victory:   Cantonese dict toggle + clean Restart + mid-combat Tween Restart

var main: Main = null
var _stomp_observed: bool = false
var _windup_observed: bool = false
var _midword_parry_done: bool = false
var _delayed_spawn_observed: bool = false
var _drop_roof_landed_count: int = 0
var _archetypes_seen: Dictionary = {}
var _hooked_ids: Dictionary = {}
var _total_frames: int = 0
const SIM_FPS := 60.0
const MAX_QA_FRAMES := 30000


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
		if main != null and is_instance_valid(main):
			_observe_runtime_state()


func _observe_runtime_state() -> void:
	if _has_pending_spawns():
		_delayed_spawn_observed = true
	for z in main._active_zombies:
		if is_instance_valid(z):
			_archetypes_seen[z.variant] = true
			_hook_zombie_signals(z)
			if z.variant == "butcher" or z.variant == "alpha":
				_check_butcher_windup(z)


func _has_pending_spawns() -> bool:
	var pending = main.get("_pending_spawns")
	if pending is Array:
		return not pending.is_empty()
	return false


func _has_alive_zombies() -> bool:
	for z in main._active_zombies:
		if is_instance_valid(z) and not z.is_dead:
			return true
	return false


func _hook_zombie_signals(z: Zombie3D) -> void:
	var id := z.get_instance_id()
	if _hooked_ids.has(id):
		return
	_hooked_ids[id] = true
	for sig in z.get_signal_list():
		var sname := String(sig["name"])
		var sl := sname.to_lower()
		if "stomp" in sl:
			if not z.is_connected(sname, _on_boss_stomp_detected):
				z.connect(sname, _on_boss_stomp_detected)
		elif "windup" in sl:
			if not z.is_connected(sname, _on_cleaver_windup_detected):
				z.connect(sname, _on_cleaver_windup_detected)
		elif "landed_heavy" in sl or "landed" in sl:
			if not z.is_connected(sname, _on_drop_roof_landed):
				z.connect(sname, _on_drop_roof_landed)


func _on_boss_stomp_detected(_a = null, _b = null, _c = null) -> void:
	_stomp_observed = true


func _on_cleaver_windup_detected(_a = null, _b = null, _c = null) -> void:
	_windup_observed = true


func _on_drop_roof_landed(_a = null, _b = null, _c = null) -> void:
	_drop_roof_landed_count += 1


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


func _wait_for_zombie_grounded(z: Zombie3D, parry_cleavers: bool = true) -> void:
	var w_guard := 0
	while is_instance_valid(z) and not z.is_dead and z.global_position.y > 0.25 and w_guard < 150:
		w_guard += 1
		if parry_cleavers and not main._active_projectiles.is_empty():
			await _parry_any_active_cleaver()
		await _step(1)


func _kill_zombie_letter_by_letter(z: Zombie3D, parry_cleavers: bool = true) -> void:
	await _wait_for_zombie_grounded(z, parry_cleavers)
	var guard := 0
	while is_instance_valid(z) and not z.is_dead and guard < 120:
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


func _clear_rest_of_beat(beat_idx: int, parry_cleavers: bool = true, skip_variant: String = "") -> void:
	var loop_guard := 0
	while main._state == Main.State.COMBAT and main._beat_index == beat_idx and loop_guard < 2400:
		loop_guard += 1
		if parry_cleavers and not main._active_projectiles.is_empty():
			await _parry_any_active_cleaver()
			continue

		var target: Zombie3D = null
		if main._locked_zombie != null and is_instance_valid(main._locked_zombie) and not main._locked_zombie.is_dead:
			if skip_variant.is_empty() or main._locked_zombie.variant != skip_variant:
				target = main._locked_zombie
		if target == null:
			for z in main._active_zombies:
				if is_instance_valid(z) and not z.is_dead:
					if skip_variant.is_empty() or z.variant != skip_variant:
						target = z
						break

		if target != null:
			await _kill_zombie_letter_by_letter(target, parry_cleavers)
			continue

		if _has_pending_spawns():
			_delayed_spawn_observed = true
			await _step(1)
			continue

		# No eligible alive zombies and no pending spawns
		if not skip_variant.is_empty():
			break
		await _step(1)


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
	for bprop in ["_is_winding_up", "_is_winding_up_cleaver"]:
		var is_wu = butcher.get(bprop)
		if is_wu != null and bool(is_wu):
			_windup_observed = true


func _trigger_lpg_boom_cleanly(beat_idx: int) -> void:
	_assert_true(main._lpg_available, "LPG tank must be available on Beat %d" % (beat_idx + 1))
	var lpg_first := main._lpg_word.substr(0, 1)

	# Ensure at least one zombie is alive before triggering BOOM (wait for delayed spawns if needed)
	if not _has_alive_zombies() and _has_pending_spawns():
		await _wait_until(func(): return _has_alive_zombies(), 8.0, "Beat %d wait for zombie before LPG" % (beat_idx + 1))

	# If locked zombie is mid-word, finish it first so current_typed == 0
	if main._locked_zombie != null and is_instance_valid(main._locked_zombie) and not main._locked_zombie.is_dead and main._locked_zombie.typed_count > 0:
		await _kill_zombie_letter_by_letter(main._locked_zombie, true)
		await _step(2)

	# Try pressing LPG first letter; if a same-initial zombie eats it (no LPG priority), kill that zombie and retry!
	var attempt := 0
	while main._lpg_available and not main.alley.lpg_exploded and attempt < 6:
		attempt += 1
		if not main._active_projectiles.is_empty():
			await _parry_any_active_cleaver()
			continue
		if not _has_alive_zombies() and _has_pending_spawns():
			await _wait_until(func(): return _has_alive_zombies(), 8.0, "Beat %d wait for delayed zombie for LPG" % (beat_idx + 1))
		if not main._lpg_available:
			break
		await _press_letter(lpg_first)
		if main._lpg_locked:
			var rest := main._lpg_word.substr(main._lpg_typed)
			await _type_word(rest)
			await _step(4)
			break
		elif main._locked_zombie != null and is_instance_valid(main._locked_zombie) and not main._locked_zombie.is_dead:
			# Same-first-letter zombie absorbed the key; finish it and retry BOOM on remaining targets
			await _kill_zombie_letter_by_letter(main._locked_zombie, true)
			await _step(2)

	_assert_true(main.alley.lpg_exploded, "LPG tank must explode on Beat %d after typing %s" % [beat_idx + 1, main._lpg_word])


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
	# 0. TITLE State, 8-Beat Campaign Check & Dict Toggle Sanity
	# ------------------------------------------------------------------
	_assert_true(main._state == Main.State.TITLE, "Initial state should be TITLE")
	_assert_true(main.BEATS.size() == 8, "v5.0 Chapter 1 must have exactly 8 beats (got %d)" % main.BEATS.size())
	_assert_true(main.hud != null and main.rig != null and main.alley != null and main.audio != null, "Core subsystems must exist")

	main.hud._on_toggle_dict_mode()
	_assert_true(main._use_cantonese_dict == true, "Dict toggle should switch to Cantonese mode")
	main.hud._on_toggle_dict_mode()
	_assert_true(main._use_cantonese_dict == false, "Dict toggle should switch back to English mode")
	print("[QA][PASS] Title state, 8-Beat campaign & dict toggle verified")

	# Start Run 1 (English Arcade)
	main.hud.start_requested.emit()
	await _step(2)
	_assert_true(main._state == Main.State.ADVANCING, "Should enter ADVANCING after start_requested")
	_assert_true(main._hp == Main.MAX_HP and main._shotgun_shells == 3, "Initial HP=5 and shells=3")

	# ------------------------------------------------------------------
	# BEAT 1/8 (idx=0): Wrong Key Miss + Final-Letter Kill + Zombie Bite
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 0, 14.0, "Beat 1 COMBAT"), "Beat 1 failed to enter COMBAT")
	if main._active_zombies.size() < 2 and _has_pending_spawns():
		await _wait_until(func(): return main._active_zombies.size() >= 2, 6.0, "Beat 1 second zombie spawn")
	_assert_true(main._active_zombies.size() >= 2, "Beat 1 should spawn at least 2 zombies")
	print("[QA] Beat 1/8 COMBAT started (%d active zombies)" % main._active_zombies.size())

	# 1A. Wrong key miss
	var wrong_ch := _pick_safe_wrong_key()
	var misses_before := main._misses
	await _press_letter(wrong_ch)
	_assert_true(main._misses == misses_before + 1 and main._combo == 0, "Wrong key '%s' must increment misses & reset combo" % wrong_ch)
	print("[QA][PASS] Beat 1 wrong key miss ('%s') verified" % wrong_ch)

	# 1B. Kill 1 zombie letter-by-letter (prefer lock-switch to secondary)
	var locked_z: Zombie3D = main._locked_zombie
	var secondary_z: Zombie3D = null
	for z in main._active_zombies:
		if is_instance_valid(z) and not z.is_dead and z != locked_z:
			secondary_z = z
			break
	_assert_true(secondary_z != null, "Expected a secondary zombie in Beat 1")
	var first_kill_z := secondary_z if secondary_z.get_next_letter() != locked_z.get_next_letter() else locked_z
	var score_before := main._score
	await _kill_zombie_letter_by_letter(first_kill_z, false)
	_assert_true(first_kill_z.is_dead and main._score > score_before, "Final-letter kill must kill zombie and award score")
	print("[QA][PASS] Beat 1 target lock-switch & final-letter kill verified")

	# 1C. Let remaining zombie walk up and bite player (-1 HP -> HP=4)
	var hp_before_bite := main._hp
	var bite_ok := await _wait_until(func(): return main._hp < hp_before_bite, 18.0, "Beat 1 zombie bite")
	_assert_true(bite_ok and main._hp == hp_before_bite - 1 and main._combo == 0, "Zombie bite must reduce HP by 1 and reset combo")
	print("[QA][PASS] Beat 1 zombie bite verified (HP %d -> %d)" % [hp_before_bite, main._hp])

	# Finish Beat 1 (including any delayed reinforcements)
	await _clear_rest_of_beat(0, true)

	# ------------------------------------------------------------------
	# BEAT 2/8 (idx=1): Butcher Cleaver Windup + Mid-Word Panic Parry + 1st LPG BOOM
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 1, 16.0, "Beat 2 COMBAT"), "Beat 2 failed to enter COMBAT")
	_assert_true(main._lpg_available, "Beat 2 should have 1st LPG tank available")
	_assert_true(main._shotgun_shells == 4, "Shotgun should refill +1 shell on Beat 2 (expected 4, got %d)" % main._shotgun_shells)
	print("[QA] Beat 2/8 COMBAT started (1st LPG available, shells=%d)" % main._shotgun_shells)

	# Wait for butcher if delayed
	if _find_variant("butcher") == null and _has_pending_spawns():
		await _wait_until(func(): return _find_variant("butcher") != null, 8.0, "Beat 2 butcher spawn")
	var b2_butcher := _find_variant("butcher")
	_assert_true(b2_butcher != null, "Beat 2 must have a butcher zombie")

	# Attempt mid-word setup (handles both LPG-first and Zombie-first lock priority!)
	await _wait_for_zombie_grounded(b2_butcher, true)
	await _press_letter(b2_butcher.get_next_letter())
	if main._lpg_locked:
		var rest_lpg := main._lpg_word.substr(main._lpg_typed)
		await _type_word(rest_lpg)
		await _step(4)
		_assert_true(main.alley.lpg_exploded, "Beat 2 1st LPG tank must explode after typing BOOM")
		print("[QA][PASS] Beat 2 1st LPG '%s' priority explosion verified" % main._lpg_word)
	else:
		var midword_z: Zombie3D = main._locked_zombie
		_assert_true(midword_z != null and is_instance_valid(midword_z) and midword_z.typed_count == 1, "Should be mid-word (typed_count=1) on Beat 2 zombie")
		var cleaver_spawned := await _wait_until(func(): return not main._active_projectiles.is_empty(), 10.0, "Beat 2 butcher cleaver throw")
		_assert_true(cleaver_spawned, "Beat 2 butcher must throw a cleaver")
		_assert_true(_windup_observed, "Butcher cleaver windup state should be observed")
		_assert_true(midword_z.typed_count == 1, "Target zombie should still be mid-word before panic parry")
		_assert_true(await _parry_any_active_cleaver() and main._parries >= 1, "Mid-word panic parry must succeed")
		_midword_parry_done = true
		print("[QA][PASS] Beat 2 butcher cleaver windup + mid-word panic parry verified (parries=%d)" % main._parries)

		# Finish mid-word zombie, then wipe remaining Beat 2 target(s) with LPG BOOM
		await _kill_zombie_letter_by_letter(midword_z, true)
		await _step(2)
		await _trigger_lpg_boom_cleanly(1)
		print("[QA][PASS] Beat 2 1st LPG '%s' explosion kill verified" % main._lpg_word)

	await _clear_rest_of_beat(1, true)

	# ------------------------------------------------------------------
	# BEAT 3/8 (idx=2): 金龍冰室 Crawler Side Ambush + Delayed Reinforcements
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 2, 16.0, "Beat 3 COMBAT"), "Beat 3 failed to enter COMBAT")
	print("[QA] Beat 3/8 COMBAT started (金龍冰室 Crawler ambush)")

	var b3_crawler_seen := false
	var b3_guard := 0
	while main._state == Main.State.COMBAT and main._beat_index == 2 and b3_guard < 2000:
		b3_guard += 1
		if _find_variant("crawler") != null:
			b3_crawler_seen = true
		if not main._active_projectiles.is_empty():
			await _parry_any_active_cleaver()
			continue
		if _has_alive_zombies():
			var z: Zombie3D = main._locked_zombie if (main._locked_zombie != null and is_instance_valid(main._locked_zombie) and not main._locked_zombie.is_dead) else _find_non_variant("__none__")
			if z != null:
				if z.variant == "crawler":
					b3_crawler_seen = true
				await _kill_zombie_letter_by_letter(z, true)
		elif _has_pending_spawns():
			_delayed_spawn_observed = true
			await _step(1)
		else:
			await _step(1)

	_assert_true(b3_crawler_seen, "Beat 3 (金龍冰室) must spawn at least one crawler zombie")
	print("[QA][PASS] Beat 3 金龍冰室 crawler ambush & clear verified")

	# ------------------------------------------------------------------
	# BEAT 4/8 (idx=3): 90° Sauna Turn + Butcher Cleaver Hit on Player (-1 HP)
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 3, 18.0, "Beat 4 COMBAT"), "Beat 4 failed to enter COMBAT")
	print("[QA] Beat 4/8 COMBAT started (90° Sauna turn, HP=%d)" % main._hp)

	# Quickly clear currently active non-butchers without waiting on delayed spawns,
	# so we catch the butcher's very first cleaver throw at mid-range!
	if _find_variant("butcher") == null and _has_pending_spawns():
		await _wait_until(func(): return _find_variant("butcher") != null, 8.0, "Beat 4 butcher spawn")
	var b4_butcher := _find_variant("butcher")
	_assert_true(b4_butcher != null, "Beat 4 must have a butcher zombie for cleaver hit test")

	var b4_initial: Array = main._active_zombies.duplicate()
	for z_item in b4_initial:
		var z: Zombie3D = z_item
		if is_instance_valid(z) and not z.is_dead and z.variant != "butcher" and main._active_projectiles.is_empty():
			await _kill_zombie_letter_by_letter(z, false)

	# Wait for butcher to throw a cleaver, then intentionally take the hit (-1 HP -> HP=3)
	_assert_true(await _wait_until(func(): return not main._active_projectiles.is_empty(), 10.0, "Beat 4 butcher cleaver throw"), "Beat 4 butcher must throw a cleaver")
	var hp_before_cleaver := main._hp
	var cleaver_hit_ok := await _wait_until(func(): return main._hp < hp_before_cleaver and main._active_projectiles.is_empty(), 10.0, "Beat 4 cleaver hit player")
	_assert_true(cleaver_hit_ok and main._hp == hp_before_cleaver - 1, "Uncountered cleaver must hit player (-1 HP)")
	print("[QA][PASS] Beat 4 cleaver hit on player verified (HP %d -> %d)" % [hp_before_cleaver, main._hp])

	await _clear_rest_of_beat(3, true)

	# ------------------------------------------------------------------
	# BEAT 5/8 (idx=4): Hostage Rescue (+1 HP Heal)
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 4, 16.0, "Beat 5 COMBAT"), "Beat 5 failed to enter COMBAT")
	_assert_true(main._hostage_active and main._hostage_timer > 0.0, "Beat 5 must activate hostage rescue timer")
	var hp_before_rescue := main._hp
	_assert_true(hp_before_rescue < Main.MAX_HP, "HP should be below MAX_HP so hostage heal is observable (got %d)" % hp_before_rescue)
	print("[QA] Beat 5/8 COMBAT started (hostage timer=%.1fs, HP=%d)" % [main._hostage_timer, hp_before_rescue])

	await _clear_rest_of_beat(4, true)
	await _step(4)
	_assert_true(main._hostage_saved, "Clearing Beat 5 in time must save hostage")
	_assert_true(main._hp == mini(Main.MAX_HP, hp_before_rescue + 1), "Hostage rescue must heal +1 HP")
	print("[QA][PASS] Beat 5 hostage rescue & +1 HP heal verified (HP %d -> %d)" % [hp_before_rescue, main._hp])

	# ------------------------------------------------------------------
	# BEAT 6/8 (idx=5): Riot 2-Phase Armor Break + HK-870 Shotgun Blast
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 5, 16.0, "Beat 6 COMBAT"), "Beat 6 failed to enter COMBAT")
	print("[QA] Beat 6/8 COMBAT started (Riot shield + Shotgun test, shells=%d)" % main._shotgun_shells)

	# Wait for riot if delayed, and clear currently active non-riot escorts so riot gets locked
	if _find_variant("riot") == null and _has_pending_spawns():
		await _wait_until(func(): return _find_variant("riot") != null, 8.0, "Beat 6 riot spawn")
	var b6_riot := _find_variant("riot")
	_assert_true(b6_riot != null, "Beat 6 must spawn an armored riot zombie")
	_assert_true(b6_riot.get_remaining_phases() >= 2, "Riot zombie must have at least 2 armor phases (got %d)" % b6_riot.get_remaining_phases())

	var b6_initial: Array = main._active_zombies.duplicate()
	for z_item in b6_initial:
		var z: Zombie3D = z_item
		if is_instance_valid(z) and not z.is_dead and z != b6_riot:
			await _kill_zombie_letter_by_letter(z, true)
	await _wait_for_zombie_grounded(b6_riot, true)

	# Break Riot Phase 1 shield via letter-by-letter typing!
	var riot_phases_start := b6_riot.get_remaining_phases()
	var p1_word := b6_riot.word
	for ci in range(p1_word.length()):
		if not main._active_projectiles.is_empty():
			await _parry_any_active_cleaver()
		if not is_instance_valid(b6_riot) or b6_riot.is_dead:
			break
		var nxt := b6_riot.get_next_letter()
		if not nxt.is_empty():
			await _press_letter(nxt)
	_assert_true(not b6_riot.is_dead and b6_riot.get_remaining_phases() == riot_phases_start - 1, "Breaking riot Phase 1 shield must advance riot to Phase 2 (phases=%d)" % b6_riot.get_remaining_phases())
	print("[QA][PASS] Beat 6 riot 2-phase shield break verified (remaining phases=%d)" % b6_riot.get_remaining_phases())

	# Fire HK-870 Shotgun Blast to finish remaining primary target!
	var shells_before := main._shotgun_shells
	_assert_true(shells_before > 0, "Must have shotgun shells before Beat 6 blast")
	var primary_before: Zombie3D = main._locked_zombie
	var primary_phases_before := primary_before.get_remaining_phases() if (primary_before != null and is_instance_valid(primary_before)) else 1
	main.hud.shotgun_pressed.emit()
	await _step(4)
	_assert_true(main._shotgun_shells == shells_before - 1, "Shotgun blast must consume 1 shell")
	_assert_true(primary_before == null or not is_instance_valid(primary_before) or primary_before.is_dead or primary_before.get_remaining_phases() < primary_phases_before, "HK-870 shotgun blast must kill or break phase on primary locked target")
	print("[QA][PASS] Beat 6 HK-870 shotgun blast verified (shells %d -> %d)" % [shells_before, main._shotgun_shells])

	await _clear_rest_of_beat(5, true)

	# ------------------------------------------------------------------
	# BEAT 7/8 (idx=6): 2nd LPG "BOOM" (relocate_lpg) + Multi-Wave Reinforcements
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 6, 16.0, "Beat 7 COMBAT"), "Beat 7 failed to enter COMBAT")
	_assert_true(main._lpg_available and not main.alley.lpg_exploded, "Beat 7 must relocate & re-arm 2nd LPG tank")
	print("[QA] Beat 7/8 COMBAT started (2nd LPG tank armed + multi-wave reinforcements)")

	await _trigger_lpg_boom_cleanly(6)
	print("[QA][PASS] Beat 7 2nd LPG '%s' explosion verified" % main._lpg_word)

	await _clear_rest_of_beat(6, true)
	print("[QA][PASS] Beat 7 multi-wave reinforcements cleared")

	# ------------------------------------------------------------------
	# BEAT 8/8 (idx=7): 3-Phase Red-Eyed Alpha Boss Kill + Stomp + Victory
	# ------------------------------------------------------------------
	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 7, 16.0, "Beat 8 COMBAT"), "Beat 8 failed to enter COMBAT")
	if _find_variant("alpha") == null and _has_pending_spawns():
		await _wait_until(func(): return _find_variant("alpha") != null, 10.0, "Beat 8 Alpha Boss spawn")
	var alpha := _find_variant("alpha")
	_assert_true(alpha != null and alpha.is_alpha, "Beat 8 must spawn Red-Eyed Alpha Boss")
	_assert_true(alpha.get_remaining_phases() == 3, "Alpha Boss must start with 3 phases")
	print("[QA] Beat 8/8 COMBAT started (Red-Eyed Alpha Boss phases=%d, HP=%d)" % [alpha.get_remaining_phases(), main._hp])

	# If Beat 2 took LPG-first priority branch, perform mid-word panic parry here!
	if not _midword_parry_done:
		var parry_target: Zombie3D = _find_non_variant("alpha")
		if parry_target == null:
			parry_target = alpha
		await _wait_for_zombie_grounded(parry_target, false)
		await _press_letter(parry_target.get_next_letter())
		var got_c := await _wait_until(func(): return not main._active_projectiles.is_empty(), 10.0, "Beat 8 mid-word cleaver parry")
		_assert_true(got_c, "Expected Beat 8 cleaver throw for mid-word parry")
		_assert_true(await _parry_any_active_cleaver(), "Beat 8 mid-word panic parry must succeed")
		_midword_parry_done = true
		print("[QA][PASS] Beat 8 mid-word panic parry verified (parries=%d)" % main._parries)

	_assert_true(_windup_observed and _midword_parry_done, "Both butcher cleaver windup and mid-word panic parry must be verified")

	# Clear escort zombies & delayed escorts before finishing Alpha Boss
	await _clear_rest_of_beat(7, true, "alpha")
	await _wait_for_zombie_grounded(alpha, true)

	# Fight Alpha Boss across all 3 phases, pacing safely to trigger & observe stomp
	for expected_phase_left in [3, 2, 1]:
		_assert_true(alpha.get_remaining_phases() == expected_phase_left, "Expected Alpha Boss phases_left=%d, got %d" % [expected_phase_left, alpha.get_remaining_phases()])

		if not _stomp_observed and alpha.get_distance_to_player() > 3.6:
			var wait_frames := 0
			var prev_shake: float = float(main.rig._shake_amount)
			while wait_frames < 150 and is_instance_valid(alpha) and not alpha.is_dead and alpha.get_distance_to_player() > 3.2 and not _stomp_observed:
				if not main._active_projectiles.is_empty():
					await _parry_any_active_cleaver()
				var cur_shake: float = float(main.rig._shake_amount)
				if cur_shake > prev_shake + 0.08:
					_stomp_observed = true
				prev_shake = cur_shake
				await _step(2)
				wait_frames += 2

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

	# Clear any final delayed escorts if Beat 8 spawned reinforcements
	await _clear_rest_of_beat(7, true)

	# Wait for Victory End Screen
	_assert_true(await _wait_until(func(): return main._state == Main.State.ENDED, 8.0, "Victory ENDED state"), "Game should reach ENDED state after Beat 8 clear")
	_assert_true(main.hud._end_overlay.visible, "End overlay must be visible on victory")
	_assert_true(main._hp > 0, "Player should finish Beat 8 alive")
	_assert_true(is_equal_approx(Engine.time_scale, 1.0), "Engine.time_scale must reset to 1.0 on end screen")
	_assert_true(_stomp_observed, "Red-Eyed Alpha Boss stomp must be observed during Beat 8")
	_assert_true(_delayed_spawn_observed, "Delayed mid-wave reinforcements (_pending_spawns) must be observed during v5.0 8-beat campaign")
	for req_arch in ["walker", "butcher", "triad", "riot", "crawler", "alpha"]:
		_assert_true(_archetypes_seen.has(req_arch), "Expected all 6 zombie archetypes to appear; missing '%s'" % req_arch)
	print("[QA][PASS] Victory end screen verified (score=%d, max_combo=%d, parries=%d, drop_roof_landings=%d)" % [
		main._score, main._max_combo, main._parries, _drop_roof_landed_count
	])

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
	_assert_true(not _has_pending_spawns(), "Restart must clear _pending_spawns")

	_assert_true(await _wait_until(func(): return main._state == Main.State.COMBAT and main._beat_index == 0, 14.0, "Cantonese Run Beat 1 COMBAT"), "Cantonese restart Beat 1 failed to enter COMBAT")
	var hk_z: Zombie3D = main._locked_zombie
	_assert_true(hk_z != null and not hk_z.word_hint.is_empty(), "Cantonese dict mode zombie must have a Cantonese word_hint")
	print("[QA][PASS] Cantonese dict mode active on Restart: word='%s' hint='%s'" % [hk_z.word, hk_z.word_hint])

	# Kill 1 Cantonese zombie (spawns blood pool + scale tween), then IMMEDIATELY Restart mid-combat
	# to stress-test Tween / Timer / _pending_spawns cleanup ("Target object freed before starting" guard!)
	await _kill_zombie_letter_by_letter(hk_z, false)
	await _step(2)
	main.hud.restart_requested.emit()
	await _step(25)
	_assert_true(main._beat_index == 0 and main._hp == Main.MAX_HP and main._score == 0 and not _has_pending_spawns(), "Mid-combat Restart must cleanly reset game state")
	print("[QA][PASS] Mid-combat Restart & blood-pool tween cleanup verified")

	# Clean teardown
	main.queue_free()
	await _step(4)

	print("=== QA_PLAYTHROUGH_ALL_PASSED ===")
	quit(0)
GDEOF

echo ""
echo "[QA 4/4] Running embedded full v5.0 8-beat letter-by-letter playthrough..."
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
echo " [QA RESULT] ALL v5.0 8-BEAT CHECKS PASSED!"
echo "=================================================================="
exit 0
