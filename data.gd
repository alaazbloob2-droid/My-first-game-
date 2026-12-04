extends Node

const GRID_STEP := 100.0
const CITY_HALF := 400.0
const SUB_LINES := [400.0, 600.0, 800.0]
const ROAD_HALF := 7.0
const OUTER_HALF := 1150.0
const LOOP_R := 950.0
const RING_R := 600.0
const RING_H := 9.0
const RING_W := 9.0
const RIVER_X := 760.0
const RIVER_HALF := 32.0
const WATER_Y := -2.5
const BRIDGE_ZS := [-600.0, 0.0, 600.0]
const DESERT_START := 800.0

const DISTRICTS := {
	"downtown": {"name": "Downtown", "pos": Vector3(-150, 0, -150), "color": Color(0.3, 0.7, 1.0)},
	"suburbs": {"name": "Suburbs", "pos": Vector3(200, 0, 700), "color": Color(0.5, 1.0, 0.5)},
	"riverside": {"name": "Riverside", "pos": Vector3(830, 0, 300), "color": Color(0.5, 0.8, 1.0)},
	"desert": {"name": "Desert", "pos": Vector3(1050, 0, 300), "color": Color(1.0, 0.8, 0.4)},
	"highway": {"name": "Ring Highway", "pos": Vector3(600, 0, 0), "color": Color(1.0, 0.6, 0.9)},
}

const CARS := [
	{"id": "beater", "name": "Rusty Comet", "cls": "Hatchback", "price": 0, "lvl": 1,
		"power": 5.2, "top": 38.0, "grip": 0.80, "drift": 0.85, "brake": 14.0, "mass": 1.0, "tough": 0.7,
		"body": {"style": "hatch", "L": 3.9, "W": 1.72, "bh": 0.62, "rh": 0.52, "rs": 0.38, "wheel": 0.32}, "color": Color(0.55, 0.4, 0.3)},
	{"id": "sedan1", "name": "Aspen GL", "cls": "Sedan", "price": 2800, "lvl": 1,
		"power": 5.8, "top": 42.0, "grip": 0.84, "drift": 0.9, "brake": 15.0, "mass": 1.05, "tough": 0.9,
		"body": {"style": "sedan", "L": 4.6, "W": 1.8, "bh": 0.6, "rh": 0.55, "rs": 0.32, "wheel": 0.33}, "color": Color(0.85, 0.85, 0.85)},
	{"id": "van", "name": "Boxhound", "cls": "Van", "price": 3200, "lvl": 1,
		"power": 5.0, "top": 36.0, "grip": 0.78, "drift": 1.0, "brake": 13.0, "mass": 1.4, "tough": 1.4,
		"body": {"style": "van", "L": 5.1, "W": 1.95, "bh": 1.5, "rh": 0.4, "rs": 0.25, "wheel": 0.36}, "color": Color(0.9, 0.75, 0.2)},
	{"id": "pickup", "name": "Ranchero 78", "cls": "Pickup", "price": 4500, "lvl": 2,
		"power": 6.0, "top": 40.0, "grip": 0.78, "drift": 0.95, "brake": 14.0, "mass": 1.25, "tough": 1.3,
		"body": {"style": "pickup", "L": 5.2, "W": 1.95, "bh": 0.75, "rh": 0.6, "rs": 0.35, "wheel": 0.4}, "color": Color(0.5, 0.6, 0.75)},
	{"id": "taxi", "name": "City Cab", "cls": "Sedan", "price": 5000, "lvl": 2,
		"power": 6.2, "top": 43.0, "grip": 0.85, "drift": 0.9, "brake": 15.5, "mass": 1.05, "tough": 1.0,
		"body": {"style": "sedan", "L": 4.6, "W": 1.8, "bh": 0.6, "rh": 0.55, "rs": 0.32, "wheel": 0.33}, "color": Color(1.0, 0.8, 0.0)},
	{"id": "buggy", "name": "Sand Skimmer", "cls": "Off-road", "price": 7000, "lvl": 3,
		"power": 7.0, "top": 44.0, "grip": 0.82, "drift": 0.8, "brake": 14.0, "mass": 0.9, "tough": 0.9,
		"body": {"style": "buggy", "L": 3.6, "W": 1.85, "bh": 0.5, "rh": 0.45, "rs": 0.45, "wheel": 0.44}, "color": Color(0.9, 0.55, 0.1)},
	{"id": "hatch", "name": "Pipsqueek GT", "cls": "Hot Hatch", "price": 8200, "lvl": 3,
		"power": 7.4, "top": 47.0, "grip": 0.9, "drift": 0.85, "brake": 17.0, "mass": 0.95, "tough": 0.85,
		"body": {"style": "hatch", "L": 4.0, "W": 1.75, "bh": 0.6, "rh": 0.55, "rs": 0.35, "wheel": 0.33}, "color": Color(0.9, 0.2, 0.25)},
	{"id": "suv", "name": "Bigfoot Trail", "cls": "SUV", "price": 9500, "lvl": 4,
		"power": 6.8, "top": 42.0, "grip": 0.8, "drift": 0.95, "brake": 14.5, "mass": 1.45, "tough": 1.5,
		"body": {"style": "suv", "L": 4.9, "W": 2.0, "bh": 0.9, "rh": 0.85, "rs": 0.3, "wheel": 0.44}, "color": Color(0.2, 0.35, 0.3)},
	{"id": "tuner1", "name": "Kaze S30", "cls": "Tuner", "price": 11000, "lvl": 4,
		"power": 7.8, "top": 50.0, "grip": 0.9, "drift": 0.8, "brake": 17.0, "mass": 0.95, "tough": 0.8,
		"body": {"style": "coupe", "L": 4.3, "W": 1.78, "bh": 0.55, "rh": 0.48, "rs": 0.4, "wheel": 0.34}, "color": Color(0.95, 0.45, 0.55)},
	{"id": "muscle1", "name": "Vandal 442", "cls": "Muscle", "price": 13000, "lvl": 5,
		"power": 9.0, "top": 52.0, "grip": 0.82, "drift": 0.7, "brake": 15.0, "mass": 1.2, "tough": 1.2,
		"body": {"style": "muscle", "L": 5.0, "W": 1.95, "bh": 0.6, "rh": 0.5, "rs": 0.35, "wheel": 0.37}, "color": Color(0.1, 0.1, 0.12)},
	{"id": "tuner2", "name": "Kaze ZR", "cls": "Tuner", "price": 17000, "lvl": 6,
		"power": 8.6, "top": 55.0, "grip": 0.93, "drift": 0.78, "brake": 18.0, "mass": 0.95, "tough": 0.8,
		"body": {"style": "coupe", "L": 4.4, "W": 1.8, "bh": 0.52, "rh": 0.46, "rs": 0.42, "wheel": 0.35}, "color": Color(0.1, 0.6, 0.9)},
	{"id": "sport_sedan", "name": "Sable RS", "cls": "Sport Sedan", "price": 18000, "lvl": 6,
		"power": 8.8, "top": 55.0, "grip": 0.92, "drift": 0.82, "brake": 18.5, "mass": 1.1, "tough": 1.0,
		"body": {"style": "sedan", "L": 4.8, "W": 1.88, "bh": 0.58, "rh": 0.5, "rs": 0.34, "wheel": 0.35}, "color": Color(0.15, 0.15, 0.18)},
	{"id": "muscle2", "name": "Hellwhip R/T", "cls": "Muscle", "price": 22000, "lvl": 7,
		"power": 10.2, "top": 57.0, "grip": 0.85, "drift": 0.65, "brake": 16.5, "mass": 1.2, "tough": 1.2,
		"body": {"style": "muscle", "L": 5.05, "W": 1.98, "bh": 0.58, "rh": 0.48, "rs": 0.36, "wheel": 0.38}, "color": Color(0.75, 0.1, 0.1)},
	{"id": "rally", "name": "Siberia Evo", "cls": "Rally", "price": 26000, "lvl": 7,
		"power": 9.2, "top": 54.0, "grip": 0.95, "drift": 0.75, "brake": 18.0, "mass": 1.0, "tough": 1.1,
		"body": {"style": "hatch", "L": 4.2, "W": 1.82, "bh": 0.62, "rh": 0.55, "rs": 0.36, "wheel": 0.36}, "color": Color(0.15, 0.35, 0.8)},
	{"id": "sports1", "name": "Vipera GT", "cls": "Sports", "price": 32000, "lvl": 8,
		"power": 10.0, "top": 60.0, "grip": 0.94, "drift": 0.75, "brake": 19.0, "mass": 1.0, "tough": 0.85,
		"body": {"style": "sports", "L": 4.5, "W": 1.92, "bh": 0.5, "rh": 0.42, "rs": 0.45, "wheel": 0.35}, "color": Color(1.0, 0.3, 0.05)},
	{"id": "muscle3", "name": "Judge 500", "cls": "Muscle", "price": 34000, "lvl": 8,
		"power": 11.0, "top": 59.0, "grip": 0.86, "drift": 0.62, "brake": 17.0, "mass": 1.25, "tough": 1.25,
		"body": {"style": "muscle", "L": 5.1, "W": 2.0, "bh": 0.58, "rh": 0.47, "rs": 0.37, "wheel": 0.38}, "color": Color(0.9, 0.55, 0.05)},
	{"id": "sports2", "name": "Kestrel Turbo", "cls": "Sports", "price": 40000, "lvl": 9,
		"power": 10.6, "top": 63.0, "grip": 0.95, "drift": 0.72, "brake": 19.5, "mass": 1.0, "tough": 0.85,
		"body": {"style": "sports", "L": 4.55, "W": 1.94, "bh": 0.48, "rh": 0.41, "rs": 0.46, "wheel": 0.35}, "color": Color(0.2, 0.85, 0.7)},
	{"id": "offroad2", "name": "Baja Warthog", "cls": "Off-road", "price": 42000, "lvl": 9,
		"power": 9.4, "top": 50.0, "grip": 0.85, "drift": 0.75, "brake": 15.0, "mass": 1.35, "tough": 1.6,
		"body": {"style": "buggy", "L": 4.4, "W": 2.1, "bh": 0.65, "rh": 0.5, "rs": 0.42, "wheel": 0.52}, "color": Color(0.85, 0.3, 0.1)},
	{"id": "super1", "name": "Stratos FX", "cls": "Super", "price": 55000, "lvl": 10,
		"power": 11.5, "top": 68.0, "grip": 0.97, "drift": 0.7, "brake": 21.0, "mass": 0.95, "tough": 0.8,
		"body": {"style": "super", "L": 4.6, "W": 2.0, "bh": 0.46, "rh": 0.38, "rs": 0.5, "wheel": 0.35}, "color": Color(0.95, 0.85, 0.1)},
	{"id": "super2", "name": "Vipera Corsa", "cls": "Super", "price": 68000, "lvl": 11,
		"power": 12.2, "top": 72.0, "grip": 0.98, "drift": 0.68, "brake": 22.0, "mass": 0.95, "tough": 0.8,
		"body": {"style": "super", "L": 4.7, "W": 2.05, "bh": 0.45, "rh": 0.37, "rs": 0.52, "wheel": 0.36}, "color": Color(0.9, 0.05, 0.15)},
	{"id": "super3", "name": "Phantom V12", "cls": "Super", "price": 85000, "lvl": 12,
		"power": 13.0, "top": 76.0, "grip": 0.98, "drift": 0.66, "brake": 22.5, "mass": 1.0, "tough": 0.85,
		"body": {"style": "super", "L": 4.85, "W": 2.08, "bh": 0.44, "rh": 0.36, "rs": 0.53, "wheel": 0.37}, "color": Color(0.05, 0.05, 0.08)},
	{"id": "hyper1", "name": "Aeon One", "cls": "Hypercar", "price": 135000, "lvl": 14,
		"power": 14.5, "top": 84.0, "grip": 0.99, "drift": 0.62, "brake": 24.0, "mass": 0.98, "tough": 0.8,
		"body": {"style": "super", "L": 4.8, "W": 2.1, "bh": 0.42, "rh": 0.34, "rs": 0.55, "wheel": 0.37}, "color": Color(0.1, 0.9, 0.95)},
	{"id": "reaper", "name": "Reaper GT", "cls": "Legend", "price": 160000, "lvl": 15,
		"power": 15.0, "top": 88.0, "grip": 0.99, "drift": 0.6, "brake": 25.0, "mass": 1.05, "tough": 1.0,
		"body": {"style": "super", "L": 4.9, "W": 2.12, "bh": 0.43, "rh": 0.35, "rs": 0.54, "wheel": 0.38}, "color": Color(0.12, 0.05, 0.15)},
	{"id": "police1", "name": "Cruiser", "cls": "Police", "price": -1, "lvl": 1,
		"power": 7.6, "top": 50.0, "grip": 0.9, "drift": 0.8, "brake": 17.0, "mass": 1.1, "tough": 1.2,
		"body": {"style": "sedan", "L": 4.8, "W": 1.9, "bh": 0.6, "rh": 0.55, "rs": 0.32, "wheel": 0.35, "lightbar": true}, "color": Color(0.1, 0.1, 0.35)},
	{"id": "police2", "name": "Interceptor", "cls": "Police", "price": -1, "lvl": 1,
		"power": 10.0, "top": 62.0, "grip": 0.94, "drift": 0.75, "brake": 19.0, "mass": 1.1, "tough": 1.2,
		"body": {"style": "sports", "L": 4.7, "W": 1.95, "bh": 0.52, "rh": 0.44, "rs": 0.44, "wheel": 0.36, "lightbar": true}, "color": Color(0.05, 0.05, 0.25)},
	{"id": "traffic_sedan", "name": "Civican", "cls": "Traffic", "price": -1, "lvl": 1,
		"power": 5.5, "top": 30.0, "grip": 0.85, "drift": 0.9, "brake": 14.0, "mass": 1.0, "tough": 0.9,
		"body": {"style": "sedan", "L": 4.5, "W": 1.78, "bh": 0.6, "rh": 0.55, "rs": 0.32, "wheel": 0.33}, "color": Color(0.7, 0.7, 0.7)},
	{"id": "traffic_box", "name": "Haulmore", "cls": "Traffic", "price": -1, "lvl": 1,
		"power": 4.6, "top": 26.0, "grip": 0.8, "drift": 1.0, "brake": 12.0, "mass": 1.5, "tough": 1.5,
		"body": {"style": "van", "L": 5.2, "W": 2.0, "bh": 1.5, "rh": 0.4, "rs": 0.25, "wheel": 0.38}, "color": Color(0.75, 0.72, 0.65)},
]

const TRAFFIC_POOL := ["traffic_sedan", "traffic_sedan", "traffic_sedan", "traffic_box", "sedan1", "taxi", "van", "pickup", "hatch", "suv"]

const PAINTS := [
	{"name": "Factory", "color": Color(-1, -1, -1), "price": 0},
	{"name": "Raven Black", "color": Color(0.05, 0.05, 0.06), "price": 200},
	{"name": "Polar White", "color": Color(0.92, 0.92, 0.9), "price": 200},
	{"name": "Sunburst", "color": Color(1.0, 0.55, 0.05), "price": 400},
	{"name": "Cherry Red", "color": Color(0.85, 0.06, 0.1), "price": 400},
	{"name": "Ocean Blue", "color": Color(0.05, 0.3, 0.85), "price": 400},
	{"name": "Lime Shock", "color": Color(0.4, 0.95, 0.1), "price": 600},
	{"name": "Purple Haze", "color": Color(0.5, 0.1, 0.8), "price": 600},
	{"name": "Teal Flash", "color": Color(0.0, 0.75, 0.65), "price": 600},
	{"name": "Hot Pink", "color": Color(1.0, 0.2, 0.6), "price": 800},
	{"name": "Gold Flake", "color": Color(0.95, 0.8, 0.25), "price": 1200},
	{"name": "Gunmetal", "color": Color(0.3, 0.33, 0.38), "price": 800},
	{"name": "Sunset Fade", "color": Color(1.0, 0.4, 0.15), "price": 1500},
	{"name": "Midnight Blue", "color": Color(0.06, 0.1, 0.3), "price": 800},
	{"name": "Arctic Camo", "color": Color(0.75, 0.8, 0.75), "price": 1000},
	{"name": "Desert Tan", "color": Color(0.78, 0.65, 0.42), "price": 600},
]

const RIMS := [
	{"name": "Stock Steel", "color": Color(0.35, 0.35, 0.38), "price": 0},
	{"name": "Silver 5-Spoke", "color": Color(0.8, 0.8, 0.85), "price": 300},
	{"name": "Black Blade", "color": Color(0.08, 0.08, 0.1), "price": 500},
	{"name": "Gold Racing", "color": Color(0.9, 0.7, 0.2), "price": 900},
	{"name": "Chrome Twist", "color": Color(0.95, 0.95, 1.0), "price": 1200},
	{"name": "Neon Blue", "color": Color(0.2, 0.6, 1.0), "price": 1000},
]

const SPOILERS := [
	{"name": "None", "price": 0},
	{"name": "Ducktail", "price": 400},
	{"name": "GT Wing", "price": 900},
	{"name": "Big Mother", "price": 1600},
]

const UNDERGLOW := [
	{"name": "None", "color": Color(0, 0, 0), "price": 0},
	{"name": "Ice Blue", "color": Color(0.2, 0.6, 1.0), "price": 800},
	{"name": "Toxic Green", "color": Color(0.2, 1.0, 0.3), "price": 800},
	{"name": "Blood Red", "color": Color(1.0, 0.15, 0.15), "price": 800},
	{"name": "Violet", "color": Color(0.7, 0.2, 1.0), "price": 800},
	{"name": "Golden", "color": Color(1.0, 0.8, 0.2), "price": 800},
	{"name": "Hot Pink", "color": Color(1.0, 0.3, 0.7), "price": 800},
]

const UPGRADES := {
	"engine": {"name": "Engine", "desc": "+9% acceleration per level", "base": 900, "levels": 3},
	"turbo": {"name": "Turbo", "desc": "+7% top speed per level", "base": 1100, "levels": 3},
	"tires": {"name": "Tires", "desc": "+6% grip per level", "base": 700, "levels": 3},
	"suspension": {"name": "Suspension", "desc": "Sharper steering, less body roll", "base": 800, "levels": 3},
	"brakes": {"name": "Brakes", "desc": "+11% braking per level", "base": 600, "levels": 3},
	"nitrous": {"name": "Nitrous", "desc": "Nitro boost power and tank", "base": 1400, "levels": 3},
}

const RACES := [
	{"id": "race_first", "name": "First Gear Sprint", "district": "downtown", "lvl": 1, "reward": 1200, "xp": 120, "laps": 1,
		"route": [[-100, -100], [0, -100], [0, 0], [100, 0], [100, 100], [0, 100], [-100, 100], [-100, 0], [-100, -100]]},
	{"id": "race_neon", "name": "Neon Circuit", "district": "downtown", "lvl": 2, "reward": 2000, "xp": 180, "laps": 2,
		"route": [[-300, -300], [300, -300], [300, 300], [-300, 300]]},
	{"id": "race_river", "name": "River Run", "district": "riverside", "lvl": 4, "reward": 3000, "xp": 240, "laps": 1,
		"route": [[0, 0], [200, 0], [400, 0], [800, 0], [800, 300], [800, 600], [400, 600], [0, 600], [0, 300], [0, 0]]},
	{"id": "race_serpentine", "name": "Suburb Serpentine", "district": "suburbs", "lvl": 5, "reward": 3600, "xp": 280, "laps": 1,
		"route": [[-600, -600], [0, -600], [600, -600], [600, 0], [600, 600], [0, 600], [-600, 600], [-600, 0], [-600, -600]]},
	{"id": "race_dune", "name": "Dune Blitz", "district": "desert", "lvl": 6, "reward": 4800, "xp": 340, "laps": 1,
		"route": [[0, -950], [600, -950], [950, -950], [950, 0], [950, 600], [600, 950], [0, 950], [0, 500], [0, 0], [0, -500], [0, -950]]},
	{"id": "race_ring", "name": "Ring Rumble", "district": "highway", "lvl": 7, "reward": 5200, "xp": 360, "laps": 1,
		"route": [[-600, -600], [600, -600], [600, 600], [-600, 600]]},
	{"id": "race_crosstown", "name": "Crosstown Chaos", "district": "downtown", "lvl": 8, "reward": 6200, "xp": 400, "laps": 1,
		"route": [[-300, -300], [-300, 300], [-100, 300], [-100, 0], [100, 0], [100, 300], [300, 300], [300, -300], [100, -300], [100, -100], [-100, -100], [-300, -300]]},
	{"id": "race_grand", "name": "Sunset Grand Prix", "district": "highway", "lvl": 10, "reward": 9500, "xp": 550, "laps": 1,
		"route": [[0, -600], [600, -600], [600, -200], [800, -200], [800, 200], [600, 200], [600, 600], [0, 600], [-400, 600], [-400, 0], [-400, -400], [-100, -400], [-100, -600], [0, -600]]},
]

const JOBS := [
	{"id": "job_pizza", "name": "Pizza Rush", "district": "downtown", "lvl": 1, "reward": 500, "xp": 60, "time": 75,
		"pickup": [-150, -150], "drop": [250, 250], "blurb": "Hot pies to the office tower. Don't shake the box."},
	{"id": "job_flower", "name": "Boulevard Bouquets", "district": "downtown", "lvl": 2, "reward": 700, "xp": 80, "time": 90,
		"pickup": [150, -150], "drop": [-350, 150], "blurb": "Wedding flowers across town, gentle on the throttle."},
	{"id": "job_parts", "name": "Midnight Parts Run", "district": "suburbs", "lvl": 3, "reward": 1100, "xp": 110, "time": 110,
		"pickup": [-600, -200], "drop": [700, -600], "blurb": "Questionable crates from the docks to a lockup in the hills."},
	{"id": "job_movie", "name": "Reel Delivery", "district": "suburbs", "lvl": 4, "reward": 1300, "xp": 130, "time": 120,
		"pickup": [200, 700], "drop": [-800, 400], "blurb": "A film reel the studio swears doesn't exist."},
	{"id": "job_ice", "name": "Ice Cold Cargo", "district": "riverside", "lvl": 5, "reward": 1600, "xp": 150, "time": 130,
		"pickup": [830, 300], "drop": [-650, -650], "blurb": "Melting fast. Floor it or deliver soup."},
	{"id": "job_desert", "name": "Radiator Rescue", "district": "desert", "lvl": 6, "reward": 2000, "xp": 180, "time": 150,
		"pickup": [1000, 300], "drop": [0, -1000], "blurb": "A rally crew cooked their engine out on the dunes."},
	{"id": "job_gem", "name": "Glass Box", "district": "downtown", "lvl": 8, "reward": 2800, "xp": 240, "time": 140,
		"pickup": [350, 350], "drop": [830, -300], "blurb": "One crate. No bumps. No brakes. No questions."},
	{"id": "job_bank", "name": "The Hole in the Wall", "district": "highway", "lvl": 10, "reward": 4000, "xp": 320, "time": 160,
		"pickup": [-350, -350], "drop": [1000, -1000], "blurb": "Something heavy from a bank wall to the desert. Cops may disagree."},
]

const GETAWAYS := [
	{"id": "get_cool", "name": "Cool It", "district": "downtown", "lvl": 3, "reward": 900, "xp": 100, "heat": 2, "time": 60,
		"blurb": "Shake a two-star pursuit and lose them completely."},
	{"id": "get_ring", "name": "Ring Runner", "district": "highway", "lvl": 6, "reward": 2200, "xp": 200, "heat": 3, "time": 90,
		"blurb": "Three stars of heat on the elevated ring. Survive and vanish."},
	{"id": "get_desert", "name": "Dust Off", "district": "desert", "lvl": 9, "reward": 3600, "xp": 300, "heat": 4, "time": 110,
		"blurb": "Four stars. The desert eats slow cars."},
]

const STORY := [
	{"id": "ch1", "title": "Chapter 1 - Rubber Meets Road", "type": "race", "ref": "race_first", "reward": 1000, "xp": 150,
		"intro": [["Rex", "That heap you rolled in on? It'll die by Tuesday. Prove you can drive and I'll cut you in on work."], ["Rex", "Small loop around the block. Beat my time and the garage is yours after hours."]],
		"outro": [["Rex", "Ha! Not bad for a tourist. Keys to the garage are on the hook. Welcome to Sunset City."]], "unlock": []},
	{"id": "ch2", "title": "Chapter 2 - Grease & Grit", "type": "job", "ref": "job_pizza", "reward": 800, "xp": 150,
		"intro": [["Rex", "Delivery work. Boring, but it pays for parts. Take this order before it goes cold."]],
		"outro": [["Rex", "Word spreads fast when you're quick. A crew called the Jackals noticed you."]], "unlock": []},
	{"id": "ch3", "title": "Chapter 3 - Badge Trouble", "type": "getaway", "ref": "get_cool", "reward": 1200, "xp": 200,
		"intro": [["Vera", "The Jackals don't like new blood. Enjoy the welcome party - I hear sirens already."], ["Officer Dunn", "Unit 12, suspicious vehicle doing LAWFUL things. That's suspicious enough for me."]],
		"outro": [["Vera", "You lose heat like a pro. Maybe you're Jackal material after all."]], "unlock": []},
	{"id": "ch4", "title": "Chapter 4 - Neon Circuit", "type": "race", "ref": "race_neon", "reward": 2200, "xp": 250,
		"intro": [["Vera", "The Neon Circuit is mine. Beat me and I'll consider letting you into the crew. Lose and stay a courier."]],
		"outro": [["Vera", "Fine. You're in. Rex always said the city eats the slow ones first."]], "unlock": []},
	{"id": "ch5", "title": "Chapter 5 - Suburban Secrets", "type": "job", "ref": "job_parts", "reward": 1800, "xp": 260,
		"intro": [["Rex", "Crew work now. Crates move from the docks to a house in the suburbs. Don't look inside them, kid."]],
		"outro": [["Rex", "Those crates had police radios in them, kid. The Jackals are into something bad."]], "unlock": ["suburbs"]},
	{"id": "ch6", "title": "Chapter 6 - Dune Blitz", "type": "race", "ref": "race_dune", "reward": 3000, "xp": 300,
		"intro": [["Vera", "Desert race. The winner takes the crew's respect - and I intend to win."]],
		"outro": [["Vera", "You beat me on my own route. Marlow's going to hear about this."]], "unlock": ["desert"]},
	{"id": "ch7", "title": "Chapter 7 - The Smuggler's Run", "type": "job", "ref": "job_gem", "reward": 2600, "xp": 320,
		"intro": [["Rex", "One last Jackal job. A crate to Riverside. It's glass, it's heavy, and it's stolen. After this, we talk to the cops."]],
		"outro": [["Officer Dunn", "Well well. The glass-box car. You want to trade? I've got a deal nobody would refuse."]], "unlock": []},
	{"id": "ch8", "title": "Chapter 8 - Ring Runner", "type": "getaway", "ref": "get_ring", "reward": 3200, "xp": 350,
		"intro": [["Officer Dunn", "Three stars for the driver who flips on Marlow. Interceptors only. Make it sporting."]],
		"outro": [["Officer Dunn", "You lost my Interceptors. I'm putting that in the report. Twice."]], "unlock": ["highway"]},
	{"id": "ch9", "title": "Chapter 9 - Blackout", "type": "race", "ref": "race_crosstown", "reward": 4000, "xp": 400,
		"intro": [["Vera", "Marlow cut the street lights to hide a convoy. Race through the dark and light up the city again."]],
		"outro": [["Vera", "Lights are back. Half the city saw the Jackals' convoy run empty."]], "unlock": []},
	{"id": "ch10", "title": "Chapter 10 - Suburban Sting", "type": "job", "ref": "job_movie", "reward": 3800, "xp": 420,
		"intro": [["Officer Dunn", "The 'film reel' is Marlow's ledger. Get it before his drivers do and the DA will love you."]],
		"outro": [["Rex", "That's the whole book, kid. Marlow owns judges. We take him down his way - on the road."]], "unlock": []},
	{"id": "ch11", "title": "Chapter 11 - Dust Off", "type": "getaway", "ref": "get_desert", "reward": 4500, "xp": 450,
		"intro": [["Vera", "Marlow knows. Four stars of heat and one road out. See you at the dunes."]],
		"outro": [["Officer Dunn", "Dispatch, the suspect drove into the desert and simply... stopped existing."]], "unlock": []},
	{"id": "ch12", "title": "Chapter 12 - Sunset Grand Prix", "type": "race", "ref": "race_grand", "reward": 12000, "xp": 800,
		"intro": [["Vera", "Everything ends the way it started - a race. Marlow's watchers, my crew, your cop friend. Winner keeps the city."], ["Rex", "The Reaper GT is fueled and waiting. Go make the sunset proud, kid."]],
		"outro": [["Vera", "The city's yours, rookie. Marlow's finished, the Jackals are done, and Rex owes me a barbecue."], ["Rex", "The Reaper GT? It's yours. Don't scratch the paint... actually, scratch it. Makes it look fast."]], "unlock": ["riverside"]},
]

const CHECKPOINT_REWARD := 400
const STUNT_REWARD := 300

func get_car(id: String) -> Dictionary:
	for c in CARS:
		if c["id"] == id:
			return c
	return CARS[0]

func buyable_cars() -> Array:
	var out := []
	for c in CARS:
		if int(c["price"]) >= 0:
			out.append(c)
	return out

func upgrade_cost(cat: String, level: int) -> int:
	return int(UPGRADES[cat]["base"]) * (level + 1)

func tuned_stats(id: String, owned: Dictionary) -> Dictionary:
	var car := get_car(id)
	var up: Dictionary = owned.get("upgrades", {})
	var eng := int(up.get("engine", 0))
	var tur := int(up.get("turbo", 0))
	var tir := int(up.get("tires", 0))
	var brk := int(up.get("brakes", 0))
	return {
		"power": float(car["power"]) * (1.0 + 0.09 * eng),
		"top": float(car["top"]) * (1.0 + 0.07 * tur),
		"grip": clampf(float(car["grip"]) * (1.0 + 0.06 * tir), 0.5, 1.3),
		"drift": float(car["drift"]),
		"brake": float(car["brake"]) * (1.0 + 0.11 * brk),
		"mass": float(car["mass"]),
		"tough": float(car["tough"]),
		"nitrous": int(up.get("nitrous", 0)),
		"suspension": int(up.get("suspension", 0)),
	}

func mission_by_id(id: String) -> Dictionary:
	for r in RACES:
		if r["id"] == id:
			return r
	for j in JOBS:
		if j["id"] == id:
			return j
	for g in GETAWAYS:
		if g["id"] == id:
			return g
	return {}

func story_chapter(index: int) -> Dictionary:
	if index >= 0 and index < STORY.size():
		return STORY[index]
	return {}

func route_by_id(id: String) -> Array:
	for r in RACES:
		if r["id"] == id:
			return r["route"]
	return []

func district_at(x: float, z: float) -> String:
	if absf(x - RIVER_X) < RIVER_HALF + 30.0:
		return "riverside"
	if maxf(absf(x), absf(z)) <= CITY_HALF:
		return "downtown"
	if maxf(absf(x), absf(z)) <= 850.0:
		return "suburbs"
	if absf(x) < 850.0 and absf(z) < 850.0:
		return "highway"
	return "desert"

func traffic_car_ids() -> Array:
	return TRAFFIC_POOL
