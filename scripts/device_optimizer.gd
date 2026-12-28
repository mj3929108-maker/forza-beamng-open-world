extends Node
## Auto-Device Tier Optimizer (Low / Medium / Ultra)

enum Tier { LOW, MEDIUM, ULTRA }

var current_tier: Tier = Tier.MEDIUM

func _ready() -> void:
	Engine.max_fps = 60
	auto_detect_tier()

func auto_detect_tier() -> void:
	var ram_mb := OS.get_static_memory_usage() / (1024 * 1024)
	if OS.get_processor_count() <= 4 or ram_mb > 1800:
		apply_tier(Tier.LOW)
	elif OS.get_processor_count() >= 8:
		apply_tier(Tier.ULTRA)
	else:
		apply_tier(Tier.MEDIUM)

func apply_tier(tier: Tier) -> void:
	current_tier = tier
	var vp := get_viewport()
	match tier:
		Tier.LOW:
			vp.scaling_3d_scale = 0.72
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
		Tier.MEDIUM:
			vp.scaling_3d_scale = 0.88
			vp.msaa_3d = Viewport.MSAA_2X
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		Tier.ULTRA:
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_4X
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
