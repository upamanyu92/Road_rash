# What the race tells the outside world: sound, sparks, haptics and HUD messages hang off these. The base class does
# nothing, so the simulation runs headless in tests and in the parity check.
class_name RaceEvents
extends RefCounted


func message(_text: String, _kind := "info") -> void: pass
func lights(_n: int) -> void: pass                       # start lights lit; -1 hides them
func go() -> void: pass
func attached(_b: Biker) -> void: pass                   # (back) on the bike
func thrown(_b: Biker) -> void: pass
func weapon_changed(_b: Biker) -> void: pass
func swing(_b: Biker) -> void: pass
func hit(_by: Biker, _victim: Biker, _dmg: float, _h: Hit) -> void: pass
func crash(_b: Biker, _cause: String) -> void: pass
func land(_b: Biker, _impact: float, _air_t: float) -> void: pass
func scraping(_b: Biker, _side: int, _dt: float) -> void: pass
func slide(_b: Biker, _dt: float) -> void: pass
func body_hit(_b: Biker) -> void: pass
func car_scrape(_b: Biker, _c: Traffic.Car) -> void: pass
func rear_end(_b: Biker) -> void: pass
func horn() -> void: pass
func near_miss(_c: Traffic.Car) -> void: pass
func nitro_started(_b: Biker) -> void: pass
func cash() -> void: pass
func ending(_kind: String, _pos: int) -> void: pass
func results(_r: Dictionary) -> void: pass
func police(_state: String) -> void: pass
func shake(_a: float) -> void: pass
