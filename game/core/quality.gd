# Low / Medium / High / Ultra: every knob the renderer, world and effects read, in one table.
class_name Quality

const ORDER := ["auto", "low", "medium", "high", "ultra"]

const TIERS := {
	"low": {"scale": 0.7, "msaa": 0, "shadow": 0, "view": 700.0, "rain": 500, "particles": 160},
	"medium": {"scale": 0.85, "msaa": 0, "shadow": 1024, "view": 900.0, "rain": 900, "particles": 260},
	"high": {"scale": 1.0, "msaa": 2, "shadow": 1024, "view": 1100.0, "rain": 1400, "particles": 400},
	"ultra": {"scale": 1.0, "msaa": 4, "shadow": 2048, "view": 1400.0, "rain": 2200, "particles": 600},
}
