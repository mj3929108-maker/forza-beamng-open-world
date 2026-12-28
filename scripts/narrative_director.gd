extends Node
## AI Narrative & Cutscene Director (Missions, Dialogue, Camera3D PathFollow)

var missions: Array = [
	{
		"id": "m_explore_desert",
		"titleAr": "استكشاف الكثبان الرملية",
		"descriptionAr": "قم بقيادة سيارة الدفع الرباعي وانطلق عبر الكثبان الرملية العالية واختبر التغريز.",
		"type": "main",
		"dialogueLines": [
			{
				"speakerAr": "الموجه",
				"textAr": "أهلاً بك في عالم التطعيس. اختر لاندكروزر أو باترول وتوجه نحو الكثبان الرملية."
			}
		],
		"cameraWaypoints": [
			[
				0,
				5,
				10
			],
			[
				500,
				20,
				500
			]
		]
	},
	{
		"id": "m_city_explore",
		"titleAr": "جولة في المدينة والأبراج",
		"descriptionAr": "ادخل المدينة المفتوحة، ترجل من سيارتك واستكشف المباني والأبراج من الداخل.",
		"type": "main",
		"dialogueLines": [
			{
				"speakerAr": "الموجه",
				"textAr": "المدينة أمامك بشوارعها وأبراجها المفتوحة. جرب صعود المصاعد واستكشاف الغرف."
			}
		],
		"cameraWaypoints": [
			[
				0,
				5,
				10
			],
			[
				0,
				50,
				5000
			]
		]
	}
]
var active_mission_index: int = 0
var cutscene_playing: bool = false

@onready var path_follow: PathFollow3D = get_node_or_null("CutscenePath/CutsceneFollow")
@onready var cutscene_cam: Camera3D = get_node_or_null("CutscenePath/CutsceneFollow/CutsceneCamera")

func play_active_cutscene() -> void:
	if not path_follow or not cutscene_cam:
		return
	cutscene_playing = true
	cutscene_cam.make_current()
	var tween := create_tween()
	tween.tween_property(path_follow, "progress_ratio", 1.0, 6.0)
	tween.tween_callback(func(): cutscene_playing = false)

func get_current_mission() -> Dictionary:
	if missions.is_empty():
		return {}
	return missions[mini(active_mission_index, missions.size() - 1)]
