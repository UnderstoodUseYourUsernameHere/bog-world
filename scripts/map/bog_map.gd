class_name BogMaps
extends RefCounted

const MAPS: Array[Dictionary] = [
	{
		"id": "twin_beds",
		"title": "Ch. 1: Grandma's backyard, the twin bog beds",
		"speaker": "Aunt Mirzam",
		"story": "Autumn's just 'round the corner, kid. Ah damn, slipped my mind to put down a net, can ya do it for me, kiddo? (20, 7)",
		"quota_offset": 0,
		"layout": [
			"########################",
			"#......................#",
			"#.....########.........#",
			"#.....#brrrrb#.........#",
			"#..~~~Gbbbbbbg~~~~.....#",
			"#..~..#brrrrb#...~.....#",
			"#..~..########...~.....#",
			"#.R~.............~~~~~D#",
			"#..~.............~.~##~#",
			"#..~..########...~.~H~~#",
			"#..~..#byyyyb#...~.....#",
			"#..~~~GbbbbbbG~~~~.....#",
			"#.....#byyyyb#.........#",
			"#.....########.........#",
			"#......................#",
			"########################",
		],
	},
	{
		"id": "millrace",
		"title": "Ch. 2: Mill Spillway",
		"speaker": "Inspector Barbaray",
		"story": "Both bogs feed into the easy SPILLway! Keep water flowing to the drain so the mill doesnt... Uh, i dont know what mills do man, just get the water flowing!",
		"quota_offset": 10,
		"layout": [
			"########################",
			"#.....########.........#",
			"#..R~~GbrrrrbG~~~~~....#",
			"#.....#brrrrb#....~....#",
			"#.....########....~....#",
			"#.................~....#",
			"#.................~....#",
			"#.................~~~~.#",
			"#.................~#~D.#",
			"#.....########....~H~..#",
			"#.....#byyyyb#....~....#",
			"#..R~~GbbbbbbG~~~~~....#",
			"#.....#byyyyb#.........#",
			"#.....########.........#",
			"#......................#",
			"########################",
		],
	},
	{
		"id": "sunken_flats",
		"title": "Ch. 3: Sunken Flats",
		"speaker": "Co-op Buyer",
		"story": "The south bog drains straight to the DRAINNNN! Harvest the north (do you know what direction that is?) bed for the money to seed the bed, Bog Expansion to seal the new  beds with levees, and build your very own COLLECTOR(express kind) on the south canal",
		"quota_offset": 20,
		"layout": [
			"########################",
			"#......................#",
			"#..#####...............#",
			"#..#rrr#...............#",
			"#R~GbbbG~~~H~~D........#",
			"#..#rrr#...............#",
			"#..#####...............#",
			"#......................#",
			"#......................#",
			"#............#####.....#",
			"#............#yyy#.....#",
			"#..........R~GbbbG~~~D.#",
			"#............#yyy#.....#",
			"#............#####.....#",
			"#......................#",
			"########################",
		],
	},
]

static func get_map(map_id: String) -> Dictionary:
	for m: Dictionary in MAPS:
		if str(m["id"]) == map_id:
			return m
	return MAPS[0]

static func next_map_id(current_id: String) -> String:
	for idx in range(MAPS.size() - 1):
		if str(MAPS[idx]["id"]) == current_id:
			return str(MAPS[idx + 1]["id"])
	
	return ""
