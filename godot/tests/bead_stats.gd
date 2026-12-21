extends RefCounted
## しょくどうの つぶ あつめを 1 本 はかる（steer_trace.gd の --bead-log と smoke.gd が 同じ ものを つかう）。
## 毎コマ step(dt, lvl) を よび、おわりに summary()／line()。
##   got／count ふつうの つぶ、big 大きい つぶ、strings ぜんぶ とれた ひも、lane_changes レーンを かえた 回数
##   （レーン ＝ ±1.4 m で 分けた 3 つの 帯。0.3 m の あそび）、per10 なみに のって いる 10 秒あたりの つぶ、
##   gap_max つぶを とらなかった いちばん 長い あいだ（はじめて のって から つくまで。秒）、
##   sec_changed／sec_n はじめて のって からの 1 秒ごとの くぎりの うち かずが かわった くぎり

const BAND := 1.4
const HYST := 0.3

var t := 0.0
var ride_s := 0.0
var first_ride := -1.0
var lane := 0
var lane_changes := 0
var last_n := 0
var last_pick := -1.0
var gap_max := 0.0
var buckets := {}
var done_t := -1.0
var got := 0
var count := 0
var big := 0
var big_count := 0
var strings := 0
var strings_n := 0
var falls := 0
var bumps := 0
var saves := 0
var hearts0 := -1
var hearts := -1
var gates := ""
var picks: Array[float] = []   # とった 時（秒）


func step(dt: float, lvl) -> void:
	if done_t >= 0.0 or lvl == null or not is_instance_valid(lvl) or lvl.get("peristalsis") == null:
		return
	var peri = lvl.peristalsis
	var p = lvl.player
	t += dt
	if hearts0 < 0:
		hearts0 = p.hearts
	hearts = p.hearts
	falls = peri.falls
	bumps = peri.bumps
	saves = peri.saves
	gates = peri.gates_text()
	var b = peri.beads
	if b != null:
		got = b.got
		count = b.count
		big = b.big_got
		big_count = b.big_count
		strings = b.strings_whole
		strings_n = b.strings.size()
	if peri.riding:
		ride_s += dt
		if first_ride < 0.0:
			first_ride = t
			last_pick = t
	if first_ride >= 0.0:
		var side: float = peri._side_of(p.global_position, lvl.path.progress_at(p.global_position))
		var want := lane
		if lane == 0:
			if side > BAND + HYST:
				want = 1
			elif side < -BAND - HYST:
				want = -1
		elif lane == 1:
			if side < -BAND - HYST:
				want = -1
			elif side < BAND - HYST:
				want = 0
		else:
			if side > BAND + HYST:
				want = 1
			elif side > -BAND + HYST:
				want = 0
		if want != lane:
			lane = want
			lane_changes += 1
		var n := got + big
		if n != last_n:
			last_n = n
			gap_max = maxf(gap_max, t - last_pick)
			last_pick = t
			picks.append(t)
			buckets[int(t - first_ride)] = true
	if lvl.finished:
		done_t = t
		if first_ride >= 0.0:
			gap_max = maxf(gap_max, t - last_pick)


func summary() -> Dictionary:
	var sec_n := int(ceil((done_t if done_t >= 0.0 else t) - first_ride)) if first_ride >= 0.0 else 0
	return {"t": done_t, "got": got, "count": count, "big": big, "big_count": big_count, "strings": strings, "strings_n": strings_n,
		"lane_changes": lane_changes, "per10": (float(got + big) / ride_s * 10.0) if ride_s > 0.0 else 0.0, "gap_max": gap_max,
		"sec_changed": buckets.size(), "sec_n": sec_n, "falls": falls, "bumps": bumps, "saves": saves, "ride_s": ride_s,
		"hearts_lost": hearts0 - hearts, "gates": gates}


func line() -> String:
	var s := summary()
	return "BEADS t=%.2f got=%d/%d big=%d/%d strings=%d/%d lane_changes=%d per10s=%.1f gap_max=%.2f sec_changed=%d/%d falls=%d bumps=%d saves=%d ride_s=%.1f hearts_lost=%d gates=%s" % [
		s["t"], s["got"], s["count"], s["big"], s["big_count"], s["strings"], s["strings_n"], s["lane_changes"], s["per10"], s["gap_max"],
		s["sec_changed"], s["sec_n"], s["falls"], s["bumps"], s["saves"], s["ride_s"], s["hearts_lost"], s["gates"]]
