class_name DayClock
extends RefCounted
## Time of day. One real second is one game minute, so a full day lasts 24 real minutes.

var minutes := 8.0 * 60.0        # total game minutes since day 1, midnight
const SKY := [[0.0, "39436f"], [4.5, "39436f"], [5.7, "8a7290"], [6.8, "ffd9b8"], [8.5, "ffffff"], [16.5, "ffffff"], [18.5, "ffd29a"], [19.7, "c07f86"], [21.0, "4b4f80"], [24.0, "39436f"]]
func advance(dt: float) -> void: minutes += dt
func hour() -> float: return fmod(minutes, 1440.0) / 60.0
func day() -> int: return int(minutes / 1440.0) + 1
func text() -> String:
	var h := int(hour()); var m := int(fmod(minutes, 60.0)) / 10 * 10
	return "Day %d   %d:%02d %s" % [day(), 12 if h % 12 == 0 else h % 12, m, "am" if h < 12 else "pm"]
func sky() -> Color:
	var h := hour()
	for i in SKY.size() - 1:
		if h <= SKY[i + 1][0]: return Color(SKY[i][1]).lerp(Color(SKY[i + 1][1]), (h - SKY[i][0]) / (SKY[i + 1][0] - SKY[i][0]))
	return Color(SKY[0][1])
func sleep_till_morning() -> void:
	var m := 7.0 * 60.0; minutes = floorf((minutes - m) / 1440.0 + 1.0) * 1440.0 + m
