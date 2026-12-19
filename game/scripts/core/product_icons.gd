extends RefCounted
## Compact vector fallback. A PNG with the same item id takes precedence.
const COLORS := {
	"apple":"ef4946","orange":"ff9423","lemon":"ffdb30","honey":"ffa622","honey_apple":"ee443e","lemonade":"ffcf32",
	"un":"e7b06a","ekmek":"ee9546","peynir":"ffdc58","nal":"b4cddd","meyve_suyu":"ee5577","kumas":"61c9d4",
	"iron_ore":"9fcfee","copper_ore":"e98347","gold_ore":"ffcf28","iron_bar":"9fcfee","copper_bar":"e98347","gold_bar":"ffcf28",
	"prod_egg":"fff0c5","prod_milk":"fffefa","prod_wool":"fff7ee",
	"chicken":"fff8db","sheep":"fff9f8","cow":"fff4e4","animal_feed":"e7a054",
	"tractor":"70bf55","trailer":"739cc8","motor":"e34d42","pick":"9fcfee","extractor":"ffb526","gloves":"76c861"
}

static func path(d: String, color: String) -> String:
	return '<path d="%s" fill="#%s"/>' % [d,color]

static func texture(id: String) -> Texture2D:
	var col: String = COLORS[id]
	var shape := ""
	match id:
		"apple","honey_apple","orange","lemon":
			var d := "M50 31 C6 5 1 95 48 86 C88 102 104 12 50 31Z"
			if id=="orange":
				d = "M50 23 A34 34 0 1 1 49 23Z"
			if id=="lemon":
				d = "M12 71 Q12 29 66 23 Q88 10 87 37 Q86 82 32 83 Q10 95 12 71Z"
			shape = path(d,col)+path("M51 28 Q48 3 80 10 Q75 31 51 28Z","6cc54b")
			if id=="honey_apple":
				shape += path("M14 46 Q19 15 50 31 Q79 17 86 47 L69 44 Q63 76 53 47 L41 44 Q33 68 26 43Z","ffbb23")
		"prod_egg":
			shape = path("M50 8 C21 9 0 89 50 89 C101 89 77 8 50 8Z",col)
		"prod_wool":
			shape = path("M22 40 Q13 13 42 20 Q65 1 76 29 Q100 33 86 57 Q97 83 67 81 Q44 98 31 80 Q6 84 14 58 Q1 45 22 40Z M36 56 Q43 33 60 47 Q68 60 53 66",col)
		"prod_milk","meyve_suyu","lemonade","honey","extractor":
			var jar := id in ["honey","extractor"]
			shape = path("M22 25 H78 L85 42 V79 Q85 88 73 88 H27 Q15 88 15 79 V42Z" if jar else "M36 22 H64 V34 L75 47 V82 Q75 90 66 90 H34 Q25 90 25 82 V47 L36 34Z",col)
			shape += path("M17 12 H83 V28 H17Z" if jar else "M32 10 H68 V24 H32Z","579fda" if id=="prod_milk" else "ef7b31")
			shape += path("M37 59 L50 48 L63 59 L50 72Z","fff4d3" if id!="prod_milk" else "579fda")
			if id=="extractor":
				shape += path("M51 14 V6 H83 V13","a5cadf")
		"chicken","cow","sheep":
			if id=="chicken":
				shape = path("M30 34 Q15 5 40 17 Q54 -4 59 16 Q84 8 68 36Z","ee4138")
			else:
				shape = path("M35 35 Q-4 9 10 42 L32 55 M64 35 Q103 9 91 42 L68 55","e69a7c")
			shape += path("M50 20 C7 20 6 89 50 89 C94 89 93 20 50 20Z",col)
			if id=="sheep":
				shape += path("M25 34 Q14 11 33 15 Q45 2 59 14 Q87 7 76 35 Q62 47 51 34 Q36 47 25 34Z","fffefa")
			if id=="cow":
				shape += path("M21 41 Q30 12 50 22 Q44 46 21 41Z","886454")
			shape += path("M36 51 v3 M64 51 v3","493448")
			shape += path("M37 62 H63 L50 76Z","ffae28") if id=="chicken" else path("M30 70 Q50 55 70 70 Q78 88 50 89 Q22 88 30 70Z M42 74 h1 M57 74 h1","ffa9a1")
		"animal_feed":
			shape = path("M16 52 Q8 26 36 29 Q53 2 67 29 Q96 26 84 52Z","ffcf32")+path("M8 47 H92 L74 83 H26Z M35 62 H65",col)
		"un":
			shape = path("M25 14 H75 L65 32 Q108 88 72 89 H28 Q-8 88 35 32Z",col)+path("M31 33 H69 M50 75 V47 L37 59 M50 67 L63 53","fff6ca")
		"ekmek":
			shape = path("M12 62 Q11 24 65 20 Q102 26 86 61 Q62 91 20 82Z M32 32 L42 51 M52 24 L62 42",col)
		"peynir":
			shape = path("M10 51 L64 15 L89 31 V72 L10 87Z M10 51 L89 31 M32 65 h6 M68 53 h6 M53 34 h4",col)
		"nal":
			shape = path("M15 15 H34 Q14 70 50 70 Q86 70 66 15 H85 C123 117 -23 117 15 15Z M20 39 h2 M78 39 h2 M49 80 h2",col)
		"kumas":
			shape = path("M9 33 L64 13 Q89 10 90 44 L82 72 L30 88 Q6 86 9 33Z M12 34 Q43 26 39 84 M40 67 L85 52 M15 60 Q30 39 29 68",col)
		"pick":
			shape = path("M11 83 L61 27 L73 39 L22 92Z","ae6c36")+path("M23 12 Q81 3 91 76 L65 44Z",col)
		"tractor":
			shape = path("M12 64 V19 H51 L58 39 H88 V70 H12Z M76 39 V20",col)
			shape += path("M21 26 H43 L48 42 H21Z","c7eeff")
			shape += path("M28 47 A21 21 0 1 1 27 47Z M77 60 A14 14 0 1 1 76 60Z","493448")
			shape += path("M28 56 A12 12 0 1 1 27 56Z M77 66 A8 8 0 1 1 76 66Z","ffce42")
		"trailer":
			shape = path("M9 26 H76 L68 60 H17Z M14 43 H72 M68 60 H93 V54","739cc8")+path("M52 54 A14 14 0 1 1 51 54Z","493448")+path("M52 62 A6 6 0 1 1 51 62Z","ffffff")
		"motor":
			shape = path("M9 35 H25 V23 H63 V37 H77 V52 H89 V74 H73 V81 H21 V65 H9Z M36 11 H55 M45 11 V23 M32 46 H55 M32 58 H55",col)
		"gloves":
			shape = path("M27 88 V72 Q2 44 14 39 L30 47 L25 20 Q30 6 40 19 L44 38 V13 Q51 3 57 14 V37 L64 16 Q76 12 76 25 L71 45 Q89 19 89 40 L72 73 V88Z M27 72 H72",col)
		_:
			if id.ends_with("_ore"):
				shape = path("M8 66 L24 24 L54 11 L86 34 L93 69 L64 87 L26 85Z M24 24 L46 44 L86 34 M46 44 L32 79 M46 44 L70 81",col)
			else:
				shape = path("M7 68 L17 41 L62 18 L86 24 L94 54 L45 83Z M17 41 L40 49 L86 24 M40 49 L45 83",col)
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 100 100"><g stroke="#493448" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % shape
	if img.load_svg_from_string(svg)!=OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
