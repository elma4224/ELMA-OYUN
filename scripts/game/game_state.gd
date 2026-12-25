class_name GameState
extends RefCounted
## Everything one playthrough remembers, and every rule that changes it. Pure
## data and logic: no nodes, no files (SaveStore writes to_dict() to disk).
## The rooms, the bench and the screens only call these methods and listen to
## the signals.

signal money_changed(value: int, delta: int)
signal stones_changed
signal bin_changed
signal memory_geode_gone(id: String)       # a visitor took the humming stone, wherever it lay
signal tool_added(id: String)
signal research_done(id: String)
signal room_added(id: String, cell: Vector2i)
signal orders_changed
signal order_done(order: Dictionary, on_time: bool)
signal list_changed                        # a visitor left a list, or a stone went into its crate
signal list_over(list: Dictionary, done: bool)
signal gift_added(id: String)
signal trust_changed(who: String, level: int, went_up: bool)
signal memory_changed(id: String, status: String)
signal upkeep_changed(kind: String, low: bool)
signal story_changed
signal visitor_waiting(on: bool)
signal zone_changed(id: String)
signal drones_changed                      # bought, built, mounted, broken or mended
signal drone_broke(i: int, kind: String)
signal notice(text: String)

const VERSION := 1
const START_MONEY := 12
const TRAY_SIZE := 8
const TRAY_BIG := 6
const SHELF_SIZE := 48
const STACK_SIZE := 160
const BIN_SIZE := 5
const BIN_DEEP := 5
const ICE_EARLY := 0.35                 # ice drifts by less often while nothing on board can melt it
const MAX_ORDERS := 3
const ORDER_EVERY := 480.0             # seconds between new orders
const ORDER_SOON := 100.0              # an empty board does not stay empty for long
const FIRST_ORDER := 8.0               # the very first one comes right after the first guest
const LIST_FROM := 4                   # visits before anybody leaves a long list (GuestList)
## Upkeep: the station loses this share of a full charge per second, and what
## refills it. Every room, drone and the laser take a little more. Nothing
## breaks at zero, it only gets dim and slow.
const ENERGY_DRAIN := 1.0 / 5200.0
const ROOM_DRAIN := 0.03
const DRONE_DRAIN := 0.08
const LASER_DRAIN := 0.16
const AIR_DRAIN := 1.0 / 4600.0
const QUARTZ_CHARGE := 0.22
const POWDER_CHARGE := 0.05
const VISIT_GAP := Vector2(380, 600)     # seconds between two callers
const OWN_PLACES := 2                  # places in the ore bin that self-flying drones leave to the player
const MEMORY_GAPS := [10, 10, 10, 10, 12, 12, 14, 14, 18, 22, 24, 26]      # geodes opened between two humming stones: the first ones come sooner
const STORY_GAP := 30.0                 # the story does not keep the player waiting long
const GUEST_REST := Vector2(170, 240)   # but after a guest has left nobody knocks for this long
const LOW := 0.25
const TRUST_STEPS := [0, 4, 10, 19, 32]        # points for Mesafe, Alışveriş, Merak, Güven, Sofra
const TRUST_NAMES := ["Mesafe", "Alışveriş", "Merak", "Güven", "Sofra"]
const VISITORS := ["zib", "zub", "zab"]
const DRONE_TRIP := 95.0               # seconds a drone on its own needs for one stone
const DRONE_REST := 9.0                 # seconds a drone that flies on its own stands on its lift between two trips
const DRONE_NEAR := 19.0                # this long before its next trip it has a stone and can be seen from the windows
const MAX_DRONES := 3                  # the player's own and two in the drone room
const KIT_PRICE := 130                 # the third drone, in its box
const LASER_TIME := 60.0               # seconds the laser needs for one stone
const CARRY_TIME := 12.0               # seconds a drone needs to lay one stone on the shelf
const CARRY_LEAVES := 4                # it leaves this many in the tray
const POLISH_POWDER := 1               # powder a polish uses up
const ZONE_ENERGY := 0.2               # what drifting to another stretch of the belt takes
const TEA_TIME := 330.0                # seconds the greenhouse needs for one pot of tea
const TEA_MAX := 3

## Shells that drift past, by how many geodes were opened: [from, shell, weight].
const DRIFT := [
	[0, "standart_gri", 60], [0, "kumtasi_kehribar", 22], [6, "arduvaz_mavi", 18], [14, "demir_murdum", 14], [18, "buz_kabuk", 14],
]
## Where the station drifts (chosen in the dome): shell -> weight multiplier.
## `old` is what the place was called before (the visitors tell it, "sokaklar").
const ZONES := {
	"akinti": {"name": "Gri Akıntı", "old": ["Uru Zib", "Büyük Yol"], "text": "Her taştan biraz var.", "mult": {}},
	"kiyi": {"name": "Kehribar Kıyı", "old": ["Sela Halu", "Su Kapısı"], "text": "Kumtaşı bol. Turkuaz ve selenit çıkar, opal de buradan.", "mult": {"kumtasi_kehribar": 4.0}},
	"sayfa": {"name": "Mavi Sayfalar", "old": ["Neva Zuva", "Çocuk Evi"], "text": "Arduvaz ve buzlu taş bol. Lapis en çok burada çıkar, zümrüt gören de olmuş.",
		"mult": {"arduvaz_mavi": 4.0, "buz_kabuk": 3.0, "standart_gri": 0.4}},
	"bogaz": {"name": "Demir Boğaz", "old": ["Uru Zub", "Büyük Duvar"], "text": "Kabuklar paslı, zor kırılıyor. Yakutla elmas burada çıkar.", "mult": {"demir_murdum": 5.0, "standart_gri": 0.3}},
}

var look := CharacterData.look("")      # {"who", "suit"}: how the player looks
var player_name := ""                  # typed at the start
var money := START_MONEY
var powder := 0
var play_time := 0.0
var tutor := -1                         # step of the tutorial a new game begins with (Tutor.STEPS), -1: over
var tutor_from := {}                   # the counts it was begun anew at ({}: a new game)
var stones: Array[Dictionary] = []     # {id, mineral, quality, grams, polished, clean, place}
var bin: Array[Dictionary] = []        # uncracked: {shell, dusty, grams, memory}
var on_bench: Array[Dictionary] = []   # taken out of the bin, not opened yet (saved back into it)
var tools: Array[String] = ["hammer"]
var research: Array[String] = []
var rooms := {}                        # Vector2i -> room id
var flags := {}
var orders: Array[Dictionary] = []
var order_wait := FIRST_ORDER
var guest_list := {}                   # the long list a visitor left (GuestList.make), {} = none
var list_wait := 0.0                   # seconds until somebody may leave the next one
var gifts: Array[String] = []          # presents on the shelf (GiftData), in the order they came
var demand := {}                       # mineral -> 0.55 .. 1
var found := {}                        # mineral -> how many of it came out of its rock so far
var owed := {}                         # mineral -> how many of it should have come up since the last one
var energy := 1.0
var air := 1.0
var trust := {"zib": 0, "zub": 0, "zab": 0}
var memories := {}                     # memory id -> "found" | "open" | "given"
var zone := "akinti"
var stats := {"cracked": 0, "perfect": 0, "sold": 0, "earned": 0, "orders": 0, "caught": 0, "visits": 0, "polished": 0, "charged": 0, "cleaned": 0, "flights": 0, "mended": 0, "lists": 0}
var visits: Array[String] = []         # visit scenes already played
var visit_wait := 0.0
var guest_left := -1000.0               # when the last guest went out of the door (play_time)
var caller := ""                       # who stands at the airlock: "story:<scene>", "talk:<who>" or ""
var drones: Array[Dictionary] = [DroneData.fresh()]      # the first is the player's own (DroneData.fresh)
var parts: Array[String] = []          # drone parts bought and not mounted yet
var drone_out := false                 # the player flies the first drone right now
var on_board := 0                      # stones in its cage: they have a place in the bin
var aboard: Array[Dictionary] = []     # those stones (the station's own list)
var hum_out := false                   # a humming stone drifts where the player's drone flies, or lies in its cage
var held_drone := -1                   # somebody works on this one: it stays in
var laser_wait := 0.0
var carry_wait := CARRY_TIME
var at_bench := false                  # somebody sits before the tray: no drone reaches into it
var tea := 0                           # dried pots waiting on the rack in the greenhouse
var tea_wait := TEA_TIME
var memory_due := 0                    # the belt brings the next humming stone after this many geodes
var said: Array[String] = []           # small talk already heard (VisitData)
var story_done: Array[String] = []     # finished story steps
var ending := ""

var rng := RandomNumberGenerator.new()
var _next_id := 1
var _next_order := 1


func _init(seed_value := 0) -> void:
	rng.seed = seed_value if seed_value != 0 else randi()
	for id in Economy.PRICE:
		demand[id] = 1.0


# --- time -------------------------------------------------------------------------

## Moves the station's clock on. Called every frame while the game runs.
func tick(delta: float) -> void:
	play_time += delta
	_drain("energy", energy_use() * delta)
	_drain("air", AIR_DRAIN * (0.45 if has_room("sera") else 1.0) * delta)
	for id in demand:
		demand[id] = minf(1.0, float(demand[id]) + Economy.DEMAND_BACK * delta / 60.0)
	_wait_for_orders(delta)
	if guest_list.is_empty():
		list_wait = maxf(0.0, list_wait - delta)
	elif play_time > float(guest_list["until"]):
		_close_list(false)
	_wait_for_visitors(delta)
	_run_machines(delta)


func _drain(kind: String, amount: float) -> void:
	var before: float = get(kind)
	var now := maxf(0.0, before - amount)
	set(kind, now)
	if before >= LOW and now < LOW:
		upkeep_changed.emit(kind, true)
		notice.emit("Enerji azaldı. Lumbozun altındaki üniteye kuvars ver." if kind == "energy" else "Hava süzgeci tıkanıyor. Oturma köşesine gidip silkele.")


## Share of a full charge the station uses in a second.
func energy_use() -> float:
	var more := ROOM_DRAIN * rooms.size() + DRONE_DRAIN * drone_count() + (LASER_DRAIN if has_tool("laser") else 0.0)
	return ENERGY_DRAIN * (1.0 + more)


## Machines slow down when the station runs low; they never stop.
func machine_speed() -> float:
	return 0.5 if energy < LOW else 1.0


func _run_machines(delta: float) -> void:
	if has_room("sera") and tea < TEA_MAX:
		tea_wait -= delta
		if tea_wait <= 0.0:
			tea_wait = TEA_TIME
			tea += 1
	_run_drones(delta)
	if tidies() and not at_bench:
		var here := in_place("tray")
		if here.size() > CARRY_LEAVES:
			carry_wait -= delta * machine_speed()
			if carry_wait <= 0.0:
				carry_wait = CARRY_TIME
				_carry(here[0])
	if laser_works():
		laser_wait -= delta * machine_speed()
		if laser_wait <= 0.0:
			laser_wait = LASER_TIME
			laser_crack()


## With a storage room and two drones that fly on their own, one of them
## tidies up in between: it carries stones from the tray to the shelf, and to
## the cases when that is full.
func tidies() -> bool:
	return drone_count() > 1 and has_room("depo")


func _carry(s: Dictionary) -> void:
	var to := "shelf" if in_place("shelf").size() < SHELF_SIZE else "stack"
	if in_place(to).size() >= (SHELF_SIZE if to == "shelf" else STACK_SIZE):
		return
	s["place"] = to
	stones_changed.emit()
	if not flags.has("tidied"):
		flags["tidied"] = true
		notice.emit("Dronlardan biri tepsiyi topluyor. Taşların depoda, rafta.")


## Feeds the power unit with one quartz or one measure of powder.
func charge(with: String) -> bool:
	if energy >= 0.995:
		return false
	if with == "powder":
		if powder < 1:
			return false
		powder -= 1
		energy = minf(1.0, energy + POWDER_CHARGE)
	else:
		var q := cheapest(&"quartz")
		if q.is_empty():
			return false
		stones.erase(q)
		energy = minf(1.0, energy + QUARTZ_CHARGE)
		stones_changed.emit()
	stats["charged"] += 1
	upkeep_changed.emit("energy", energy < LOW)
	check_story()
	return true


## Feeds until the unit is full (nothing is wasted) or the fuel is gone.
## Returns how many went in.
func charge_up(with: String) -> int:
	var part := POWDER_CHARGE if with == "powder" else QUARTZ_CHARGE
	var n := 0
	while (n == 0 or 1.0 - energy >= part * 0.5) and charge(with):       # the first one always goes in
		n += 1
	return n


func clean_air() -> bool:
	if air >= 0.97:
		return false
	air = 1.0
	stats["cleaned"] += 1
	upkeep_changed.emit("air", false)
	return true


# --- geodes ------------------------------------------------------------------------

func bin_size() -> int:
	return BIN_SIZE + (BIN_DEEP if has_flag("deep_bin") else 0)


func shell_weights(where := "") -> Dictionary:
	var out := {}
	var mult: Dictionary = ZONES[zone if where == "" else where]["mult"]
	for row in DRIFT:
		if int(stats["cracked"]) >= int(row[0]):
			out[row[1]] = float(row[2]) * float(mult.get(row[1], 1.0))
	if out.has("buz_kabuk") and not has_tool("heat_gun"):
		out["buz_kabuk"] *= ICE_EARLY
	return out


## Shell -> its part (0 .. 1) of what floats in a stretch of the belt.
func shell_share(where: String) -> Dictionary:
	var w := shell_weights(where)
	var total := 0.0
	for id in w:
		total += w[id]
	for id in w:
		w[id] = float(w[id]) / total
	return w


## Mineral -> its part (0 .. 1) of the stones in a stretch of the belt, or only
## of those in shells that can be opened with what is on board.
func stone_share(where := "", open_now := false) -> Dictionary:
	var out := {}
	var shells := shell_share(where)
	for sh: String in shells:
		if open_now and sh == "buz_kabuk" and not has_tool("heat_gun"):
			continue
		var pool: Dictionary = GeodeBench.SHELLS[sh]["pool"]
		for m: StringName in pool:
			out[m] = float(out.get(m, 0.0)) + float(shells[sh]) * float(pool[m]) / 100.0
	return out


## What sits in a shell like this. A stone that stays away for longer than it
## should grows likelier from shell to shell: nobody waits for one for ever.
func pick_stone(shell: String) -> StringName:
	var pool: Dictionary = GeodeBench.SHELLS[shell]["pool"]
	var w := {}
	for m: StringName in pool:
		var late := maxf(1.0, float(owed.get(m, 0.0)))
		w[m] = float(pool[m]) * late * late
	var got := GeodeBench.roll_pool(w, rng)
	for m: StringName in pool:
		owed[m] = 0.0 if m == got else float(owed.get(m, 0.0)) + float(pool[m]) / 100.0
	return got


## "" when the station can drift there now, otherwise why not.
func zone_block(id: String) -> String:
	if not has_room("kubbe"):
		return "Bölge gözlem kubbesinden seçilir"
	if id == zone:
		return "Zaten buradayız"
	if energy < ZONE_ENERGY:
		return "Enerji yetmiyor, önce üniteye kuvars ver"
	return ""


## Waits until the moon has come to another stretch of the belt.
func set_zone(id: String) -> bool:
	if zone_block(id) != "":
		return false
	_drain("energy", ZONE_ENERGY)
	zone = id
	zone_changed.emit(id)
	return true


## A stone from the belt. Memory stones never come by chance alone: the story
## hands them out (StoryData), a drone with a near eye may bring one more.
func roll_geode(with_memory := false) -> Dictionary:
	var w := shell_weights()
	var total := 0.0
	for id in w:
		total += w[id]
	var pick := rng.randf() * total
	var shell: String = w.keys()[0]
	for id in w:
		pick -= w[id]
		if pick <= 0.0:
			shell = id
			break
	if with_memory and rng.randf() < 0.12 and StoryData.next_memory(self) != "":
		return {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": StoryData.next_memory(self)}
	return {"shell": shell, "dusty": int(stats["cracked"]) >= 4 and rng.randf() < 0.35, "grams": rng.randi_range(60, 170), "memory": ""}


func add_geode(g: Dictionary) -> bool:
	if bin.size() >= bin_size():
		return false
	bin.append(roll_geode() if _is_twin(g) else g)
	bin_changed.emit()
	return true


func _hums(g: Dictionary) -> bool:
	return g["memory"] != ""


## A humming stone that is known already, or that would be the second one on board.
func _is_twin(g: Dictionary) -> bool:
	return _hums(g) and (memories.has(g["memory"]) or has_memory_geode())


## Gives rock `i` of the bin back to the belt. A humming stone stays.
func free_geode(i: int) -> bool:
	if i < 0 or i >= bin.size() or bin[i]["memory"] != "":
		return false
	bin.remove_at(i)
	bin_changed.emit()
	return true


## Whether the tools on board can open this rock.
func can_open(g: Dictionary) -> bool:
	if g["memory"] != "":
		return has_tool("fork")
	return g["shell"] != "buz_kabuk" or has_tool("heat_gun")


## The bin is full and nothing in it or on the bench can be opened yet.
func is_blocked() -> bool:
	return bin.size() >= bin_size() and not (bin + on_bench).any(can_open)


## A humming stone goes on top and always finds room; one the player knows does not come again.
func add_memory_geode(id: String) -> void:
	if memories.has(id) or (bin + on_bench).any(func(g: Dictionary) -> bool: return g["memory"] == id):
		return
	bin.push_front({"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": id})
	bin_changed.emit()


## A humming stone is on board or on its way.
func has_memory_geode() -> bool:
	return hum_out or bin.any(_hums) or on_bench.any(_hums) or drones.any(func(d: Dictionary) -> bool: return d.has("brings") and _hums(d["brings"]))


## Takes the humming stone away (a visitor wrapped it up).
func drop_memory_geode() -> void:
	var gone: Array[String] = []
	for list: Array in [bin, on_bench]:
		for g in list.duplicate():
			if g["memory"] != "":
				list.erase(g)
				gone.append(g["memory"])
	bin_changed.emit()
	for id in gone:
		memory_geode_gone.emit(id)


## A stone the player's drone brought home.
func caught(g: Dictionary) -> bool:
	if _hums(g) and not _is_twin(g):
		add_memory_geode(g["memory"])
	elif not add_geode(g):
		return false
	stats["caught"] += 1
	check_story()
	return true


## The next geode for the bench, or {} when the bin is empty. What nobody can
## open yet waits until the others are gone.
func take_geode() -> Dictionary:
	if bin.is_empty():
		return {}
	var at := 0
	for i in bin.size():
		if bin[i]["memory"] != "" or can_open(bin[i]):
			at = i
			break
	var g: Dictionary = bin[at]
	bin.remove_at(at)
	if g["memory"] == "" and not (GeodeBench.SHELLS[g["shell"]]["pool"] as Dictionary).has(StringName(g.get("mineral", ""))):
		g["mineral"] = String(pick_stone(g["shell"]))
	on_bench.append(g)
	bin_changed.emit()
	return g


## The bench is done with a geode (opened), or puts it back into the bin.
func geode_done(g: Dictionary, put_back := false) -> void:
	on_bench.erase(g)
	if put_back:
		bin.append(g)
	bin_changed.emit()


# --- stones ------------------------------------------------------------------------

func tray_size() -> int:
	return TRAY_SIZE + (TRAY_BIG if has_flag("big_tray") else 0)


func in_place(place: String) -> Array[Dictionary]:
	return stones.filter(func(s: Dictionary) -> bool: return s["place"] == place)


func tray_free() -> int:
	return tray_size() - in_place("tray").size()


func count(mineral: StringName) -> int:
	return stones.filter(func(s: Dictionary) -> bool: return StringName(s["mineral"]) == mineral).size()


func stone(id: int) -> Dictionary:
	for s in stones:
		if s["id"] == id:
			return s
	return {}


## The least valuable stone of a kind (for fuel, samples and orders), or {}.
func cheapest(mineral: StringName) -> Dictionary:
	var best := {}
	for s in stones:
		if StringName(s["mineral"]) == mineral and (best.is_empty() or Economy.value(s) < Economy.value(best)):
			best = s
	return best


## The stones that already have a use, as id -> "order" (somebody waits for
## it) or "card" (a sample for a research card that is open now). The plainest
## ones that fit are picked.
func spoken_for() -> Dictionary:
	var out := {}
	var pick := func(fits: Callable, n: int, why: String) -> void:
		var fit := stones.filter(func(s: Dictionary) -> bool: return not out.has(s["id"]) and fits.call(s))
		fit.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Economy.value(a) < Economy.value(b))
		for i in mini(n, fit.size()):
			out[fit[i]["id"]] = why
	for o in orders:
		for w: Dictionary in o["wants"]:
			pick.call(func(s: Dictionary) -> bool: return OrderBook.fits(s, w), int(w["count"]), "order")
	var samples := {}
	for id: String in ResearchData.NODES:
		var d := ResearchData.info(id)
		if id in research or not (d["needs"] as Array).all(func(n: String) -> bool: return n in research):
			continue
		for m: StringName in d["stones"]:
			samples[m] = maxi(int(samples.get(m, 0)), int(d["stones"][m]))
	for m: StringName in samples:
		pick.call(func(s: Dictionary) -> bool: return StringName(s["mineral"]) == m, samples[m], "card")
	for l: Dictionary in guest_list.get("lines", []):
		pick.call(func(s: Dictionary) -> bool: return GuestList.fits(s, l), int(l["count"]) - int(l["have"]), "list")
	return out


## A stone out of an opened geode goes to the tray, `clean` of it (0 .. 1)
## brushed free of rock. Returns {} when the tray is full.
func add_stone(mineral: StringName, quality := "temiz", grams := 100, clean := 1.0) -> Dictionary:
	if tray_free() <= 0:
		return {}
	var s := {"id": _next_id, "mineral": String(mineral), "quality": quality, "grams": grams, "polished": false, "clean": snappedf(clean, 0.01), "place": "tray"}
	_next_id += 1
	stones.append(s)
	found[mineral] = int(found.get(mineral, 0)) + 1
	stones_changed.emit()
	return s


## The bench reports a stone taken out of its geode.
func record_crack(quality: String) -> void:
	stats["cracked"] += 1
	if quality == "kusursuz":
		stats["perfect"] += 1
	check_story()


## Carries stones from the tray to the storage room: "shelf" shows them,
## "stack" packs them into cases. Returns how many found a place.
func store_tray(place: String) -> int:
	if not has_room("depo"):
		return 0
	var room: int = (SHELF_SIZE if place == "shelf" else STACK_SIZE) - in_place(place).size()
	var moved := 0
	for s in in_place("tray"):
		if moved >= room:
			break
		s["place"] = place
		moved += 1
	if moved > 0:
		stones_changed.emit()
	return moved


## Whether the laser platform has a stone to open and a place for it in the
## tray. It leaves the humming stones, and a place for the stone on the mat.
func laser_works() -> bool:
	return has_tool("laser") and tray_free() > mini(1, on_bench.size()) and bin.any(func(g: Dictionary) -> bool: return g["shell"] != "ani_tasi")


## The laser platform opens the first waiting geode by itself: never flawless.
func laser_crack() -> Dictionary:
	for i in bin.size():
		if bin[i]["shell"] == "ani_tasi":
			continue
		var g: Dictionary = bin.pop_at(i)
		bin_changed.emit()
		var mineral := StringName(g["mineral"]) if g.has("mineral") else pick_stone(g["shell"])
		stats["cracked"] += 1
		return add_stone(mineral, "temiz" if rng.randf() < 0.55 else "catlak", int(g["grams"]))
	return {}


func polish(id: int) -> bool:
	var s := stone(id)
	if s.is_empty() or s["polished"] or not has_tool("polisher"):
		return false
	s["polished"] = true
	s["clean"] = 1.0                      # the wheel takes the last of the rock with it
	stats["polished"] += 1
	stones_changed.emit()
	return true


func add_powder(n: int) -> void:
	powder += n


func add_money(n: int) -> void:
	money += n
	if n > 0:
		stats["earned"] += n
	money_changed.emit(money, n)


func price_of(s: Dictionary) -> int:
	return Economy.value(s, float(demand.get(StringName(s["mineral"]), 1.0)))


## What a whole list would bring, each sale lowering the next one's demand.
func quote(ids: Array) -> int:
	var left := {}
	var sum := 0
	for id in ids:
		var s := stone(id)
		if s.is_empty():
			continue
		var m := StringName(s["mineral"])
		var d: float = left.get(m, demand.get(m, 1.0))
		sum += Economy.value(s, d)
		left[m] = maxf(Economy.DEMAND_MIN, d - Economy.SOLD_DROP)
	return sum


func sell(ids: Array) -> int:
	var sum := quote(ids)
	var n := 0
	for id in ids:
		var s := stone(id)
		if s.is_empty():
			continue
		var m := StringName(s["mineral"])
		demand[m] = maxf(Economy.DEMAND_MIN, float(demand.get(m, 1.0)) - Economy.SOLD_DROP)
		stones.erase(s)
		n += 1
	if n == 0:
		return 0
	stats["sold"] += n
	stones_changed.emit()
	add_money(sum)
	check_story()
	return sum


# --- tools, research, rooms ----------------------------------------------------------

func has_tool(id: String) -> bool:
	return id in tools


func has_flag(id: String) -> bool:
	return flags.get(id, false)


func has_room(id: String) -> bool:
	return id in rooms.values()


## Whether the terminal offers this tool: its research card is open.
func sells_tool(id: String) -> bool:
	if has_tool(id) or int(ToolData.info(id)["price"]) == 0:
		return false
	for r in research:
		if (ResearchData.info(r)["gives"] as Dictionary).get("tool", "") == id:
			return true
	return ToolData.info(id).get("card", "") in research


func buy_tool(id: String) -> bool:
	var price: int = ToolData.info(id)["price"]
	if not sells_tool(id) or money < price:
		return false
	add_money(-price)
	give_tool(id)
	return true


func give_tool(id: String) -> void:
	if has_tool(id):
		return
	tools.append(id)
	tool_added.emit(id)
	check_story()


## "" when the card can be opened now, otherwise why not (for the screen).
func research_block(id: String) -> String:
	if id in research:
		return "Açık"
	var d := ResearchData.info(id)
	for n in d["needs"]:
		if not n in research:
			return "Önce: %s" % ResearchData.info(n)["name"]
	if money < int(d["cost"]):
		return "%d zerre eksik" % (int(d["cost"]) - money)
	for m in d["stones"]:
		if count(m) < int(d["stones"][m]):
			return "Örnek eksik: %s" % Minerals.info(m)["tr"]
	return ""


func do_research(id: String) -> bool:
	if research_block(id) != "":
		return false
	var d := ResearchData.info(id)
	for m in d["stones"]:
		for i in int(d["stones"][m]):
			stones.erase(cheapest(m))
	research.append(id)
	var gives: Dictionary = d["gives"]
	if gives.has("flag"):
		flags[gives["flag"]] = true
	stones_changed.emit()
	add_money(-int(d["cost"]))
	research_done.emit(id)
	check_story()
	return true


## The rooms the plan offers now.
func buildable_rooms() -> Array:
	return RoomData.ROOMS.keys().filter(func(id: String) -> bool:
		return not has_room(id) and (RoomData.info(id)["open"] or _room_researched(id)))


func _room_researched(id: String) -> bool:
	for r in research:
		if (ResearchData.info(r)["gives"] as Dictionary).get("room", "") == id:
			return true
	return false


## A room needs a free cell that touches the hangar or another room.
func can_place(cell: Vector2i) -> bool:
	if not RoomData.on_grid(cell) or rooms.has(cell):
		return false
	for n in RoomData.neighbours(cell):
		if n in RoomData.HANGAR or rooms.has(n):
			return true
	return false


func room_block(id: String, cell: Vector2i) -> String:
	if not id in buildable_rooms():
		return "Bu oda için araştırma gerekiyor"
	if not can_place(cell):
		return "Buraya kenetlenemez"
	var price: int = RoomData.info(id)["price"]
	if money < price:
		return "%d zerre eksik" % (price - money)
	return ""


func build_room(id: String, cell: Vector2i) -> bool:
	if room_block(id, cell) != "":
		return false
	rooms[cell] = id
	add_money(-int(RoomData.info(id)["price"]))
	if id == "dron" and drones.size() < 2:
		add_drone()
	room_added.emit(id, cell)
	check_story()
	return true


# --- drones --------------------------------------------------------------------------

## A drone that is whole: every piece is on it and nothing is broken.
func drone_whole(i: int) -> bool:
	return i < drones.size() and (drones[i]["missing"] as Array).is_empty() and drones[i]["fault"] == ""


## Whether drone `i` goes out on its own now.
func drone_works(i: int) -> bool:
	return drone_whole(i) and drones[i]["auto"] and not (i == 0 and drone_out) and i != held_drone


## Whether drone `i` is out in the belt just now, looking for a stone by itself.
func drone_away(i: int) -> bool:
	return drone_works(i) and auto_room() > 0 and float(drones[i]["trip"]) >= DRONE_REST


## How many drones collect on their own.
func drone_count() -> int:
	return range(drones.size()).filter(func(i: int) -> bool: return drone_whole(i) and drones[i]["auto"]).size()


func _run_drones(delta: float) -> void:
	for i in drones.size():
		var d := drones[i]
		if i == 0 and drone_out:
			continue
		var cell: float = d["cell"]
		if cell < 1.0:
			d["cell"] = minf(1.0, cell + delta * machine_speed() / DroneData.CHARGE_TIME)
			_drain("energy", (float(d["cell"]) - cell) * DroneData.CHARGE_COST)
		if not drone_works(i) or auto_room() <= 0:
			continue
		d["trip"] = float(d["trip"]) - delta * machine_speed()
		if float(d["trip"]) < DRONE_NEAR and not d.has("brings"):      # in sight of the ship, with the stone in its cage
			d["brings"] = roll_geode("near_eye" in d["parts"])
		if d["trip"] <= 0.0:
			d["trip"] = trip_time(i)
			d["of"] = d["trip"]
			var stone: Dictionary = d["brings"]
			d.erase("brings")
			add_geode(stone)
			wear_drone(i, DroneData.WEAR_TRIP)


## Seconds drone `i` is away for one stone: every part helps.
func trip_time(i: int) -> float:
	return DRONE_TRIP * DroneData.trip_share(drones[i]["parts"])


## Seconds since drone `i` set out.
func trip_gone(i: int) -> float:
	var whole: float = drones[i]["of"]
	return (whole if whole > 0.0 else trip_time(i)) - float(drones[i]["trip"])


## Places left in the ore bin.
func bin_room() -> int:
	return maxi(0, bin_size() - bin.size())


## Those the drones that fly on their own may still fill: a few stay free, so
## the player can always go out and look for a humming stone.
func auto_room() -> int:
	return maxi(0, bin_size() - OWN_PLACES - bin.size() - on_board)


## Flying and knocks wear a drone. Returns what broke just now, or "". Nothing
## breaks before the player has seen the first repair (the story sets "repairs").
func wear_drone(i: int, amount: float) -> String:
	var d := drones[i]
	if d["fault"] != "" or not has_flag("repairs"):
		return ""
	d["wear"] = float(d["wear"]) + amount * float(DroneData.numbers(d["parts"])["wear"])
	if d["wear"] < 1.0:
		return ""
	return break_drone(i)


## Something comes loose: `kind` (DroneData.FAULTS), or any but the last one.
func break_drone(i: int, kind := "") -> String:
	var d := drones[i]
	if kind == "":
		var pool := DroneData.FAULTS.keys().filter(func(k: String) -> bool: return k != d["last"])
		kind = pool[rng.randi_range(0, pool.size() - 1)]
	d["fault"] = kind
	d["last"] = kind
	d["wear"] = 0.0
	flags["repairs"] = true
	drones_changed.emit()
	drone_broke.emit(i, kind)
	if not (i == 0 and drone_out):
		notice.emit("%s arızalandı. %s" % [DroneData.NAMES[i], DroneData.FAULTS[kind]["sign"]])
	return kind


## The repair is done.
func mend_drone(i: int) -> void:
	var d := drones[i]
	if d["fault"] == "":
		return
	d["fault"] = ""
	d["wear"] = rng.randf_range(-0.2, 0.2)
	stats["mended"] += 1
	drones_changed.emit()
	check_story()


## The player's drone is back on its lift.
func landed() -> void:
	drone_out = false
	hum_out = false
	on_board = 0
	aboard = []
	stats["flights"] += 1
	flags["flown"] = true
	check_story()


## A drone in its box: nine pieces the player puts together.
func add_drone() -> void:
	drones.append(DroneData.fresh(true))
	drones_changed.emit()


## Whether the terminal sells the box with the third drone.
func sells_kit() -> bool:
	return has_flag("drone_two") and has_room("dron") and drones.size() < MAX_DRONES


func buy_kit() -> bool:
	if not sells_kit() or money < KIT_PRICE:
		return false
	add_money(-KIT_PRICE)
	add_drone()
	return true


## One more piece of the box is on. Returns whether that was the last one.
func build_piece(i: int, piece: String) -> bool:
	var left: Array = drones[i]["missing"]
	left.erase(piece)
	if left.is_empty():
		drones_changed.emit()
		check_story()
	return left.is_empty()


## How many drones could still use this part.
func part_wanted(id: String) -> int:
	return drones.filter(func(d: Dictionary) -> bool: return not id in d["parts"]).size() - parts.count(id)


## Whether the terminal offers this part: its card is open and a drone lacks it.
func sells_part(id: String) -> bool:
	return DroneData.info(id)["card"] in research and part_wanted(id) > 0


func buy_part(id: String) -> bool:
	var price: int = DroneData.info(id)["price"]
	if not sells_part(id) or money < price:
		return false
	add_money(-price)
	parts.append(id)
	drones_changed.emit()
	return true


## The bought parts that fit on drone `i`.
func parts_for(i: int) -> Array:
	var out := []
	for id: String in DroneData.SHELF:
		if id in parts and not id in drones[i]["parts"]:
			out.append(id)
	return out


## The player has mounted a part.
func mount_part(i: int, id: String) -> bool:
	if not id in parts_for(i):
		return false
	parts.erase(id)
	(drones[i]["parts"] as Array).append(id)
	drones_changed.emit()
	return true


## The computer sends the drone out on its own, or keeps it on its stand.
func set_auto(i: int, on: bool) -> bool:
	if on and not "pilot" in drones[i]["parts"]:
		return false
	drones[i]["auto"] = on
	if on:
		drones[i]["trip"] = trip_time(i) * 0.4
		drones[i]["of"] = drones[i]["trip"]
	drones_changed.emit()
	check_story()
	return true


# --- orders --------------------------------------------------------------------------

## The clock for the next order only runs while one may come: nobody waits
## longer because the board was full or no guest had been here yet.
func _wait_for_orders(delta: float) -> void:
	if not can_take_orders() or orders.size() >= MAX_ORDERS:
		return
	var first: bool = int(stats["orders"]) == 0 and orders.is_empty()
	if orders.is_empty():
		order_wait = minf(order_wait, FIRST_ORDER if first else ORDER_SOON)
	order_wait -= delta
	if order_wait <= 0.0:
		order_wait = ORDER_EVERY * rng.randf_range(0.8, 1.2)
		add_order(OrderBook.first(self) if first else OrderBook.make(self, rng))


func can_take_orders() -> bool:
	return int(stats["visits"]) > 0


func add_order(o: Dictionary) -> void:
	if o.is_empty():
		return
	o["id"] = _next_order
	_next_order += 1
	orders.append(o)
	orders_changed.emit()
	notice.emit("Yeni sipariş: %s" % OrderBook.summary(o))


func order(id: int) -> Dictionary:
	for o in orders:
		if o["id"] == id:
			return o
	return {}


## The stones that would fill the order (cheapest first), or [] when some are missing.
func stones_for(o: Dictionary) -> Array:
	var used := []
	for want in o["wants"]:
		var fit := stones.filter(func(s: Dictionary) -> bool: return not s["id"] in used and OrderBook.fits(s, want))
		fit.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Economy.value(a) < Economy.value(b))
		if fit.size() < int(want["count"]):
			return []
		for i in int(want["count"]):
			used.append(fit[i]["id"])
	return used


## Fills an order. A missed time bonus only loses the bonus.
func deliver(id: int) -> bool:
	var o := order(id)
	if o.is_empty():
		return false
	var ids := stones_for(o)
	if ids.is_empty():
		return false
	for sid in ids:
		stones.erase(stone(sid))
	var on_time: bool = play_time <= float(o["bonus_until"])
	orders.erase(o)
	stats["orders"] += 1
	stones_changed.emit()
	orders_changed.emit()
	add_money(int(o["pay"]) + (int(o["bonus"]) if on_time else 0))
	add_trust(o["who"], 2 if on_time else 1)
	order_done.emit(o, on_time)
	check_story()
	return true


# --- the long list ---------------------------------------------------------------------

## A visitor on the way out leaves a list, when none is open.
func _leave_list(who: String) -> void:
	if not guest_list.is_empty() or list_wait > 0.0 or int(stats["visits"]) < LIST_FROM or trust_level(who) < 1:
		return
	var l := GuestList.make(self, who, rng)
	if l.is_empty():
		return
	guest_list = l
	list_changed.emit()
	notice.emit("%s giderken bir liste bıraktı. Hava kilidinin yanında asılı." % VisitData.who(who)["name"])


## The stones on board that line `i` of the list would take, the cheapest first.
func stones_for_line(i: int) -> Array:
	if guest_list.is_empty() or GuestList.full(guest_list["lines"][i]):
		return []
	var fit := stones.filter(func(s: Dictionary) -> bool: return GuestList.fits(s, guest_list["lines"][i]))
	fit.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Economy.value(a) < Economy.value(b))
	return fit


## One stone into the crate, the cheapest that fits or `id`. The last one closes the list.
func put_in_crate(i: int, id := -1) -> bool:
	var fit := stones_for_line(i)
	if id >= 0:
		fit = fit.filter(func(s: Dictionary) -> bool: return s["id"] == id)
	if fit.is_empty():
		return false
	var line: Dictionary = guest_list["lines"][i]
	line["have"] = int(line["have"]) + 1
	guest_list["worth"] = int(guest_list["worth"]) + price_of(fit[0])
	stones.erase(fit[0])
	stones_changed.emit()
	list_changed.emit()
	if (guest_list["lines"] as Array).all(GuestList.full):
		_close_list(true)
	return true


## What could go into the crate at once: the orders and the research samples
## keep theirs (spoken_for).
func ready_for_list() -> int:
	return spoken_for().values().count("list")


## Puts that in. Returns how many stones went.
func fill_crate() -> int:
	var why := spoken_for()
	var n := 0
	for id: int in why:
		if why[id] != "list":
			continue
		for i in (guest_list.get("lines", []) as Array).size():
			if not GuestList.full(guest_list["lines"][i]) and GuestList.fits(stone(id), guest_list["lines"][i]):
				n += 1 if put_in_crate(i, id) else 0
				break
	return n


func _close_list(done: bool) -> void:
	var l := guest_list
	var who: String = VisitData.who(l["who"])["name"]
	guest_list = {}
	list_wait = rng.randf_range(GuestList.GAP.x, GuestList.GAP.y)
	if done:
		stats["lists"] += 1
		var gift: String = l["gift"]
		if gift != "" and not gift in gifts:
			gifts.append(gift)
			gift_added.emit(gift)
		add_money(int(l["pay"]))
		add_trust(l["who"], 3)
		notice.emit("Liste tamam, sandık gitti." + (" %s sana bir hediye bıraktı: %s." % [who, String(GiftData.info(gift)["name"]).to_lower()] if gift != "" else ""))
	else:
		if int(l["worth"]) > 0:
			add_money(int(l["worth"]))
		notice.emit("Listenin günü geçti. " + ("%s sandıktaki taşların parasını bıraktı." % who if int(l["worth"]) > 0 else "Yenisi gelir."))
	list_changed.emit()
	list_over.emit(l, done)
	check_story()


func drop_order(id: int) -> void:
	orders.erase(order(id))
	orders_changed.emit()


# --- visitors ----------------------------------------------------------------------------

func trust_level(who: String) -> int:
	var p: int = trust[who]
	var lv := 0
	for i in TRUST_STEPS.size():
		if p >= TRUST_STEPS[i]:
			lv = i
	return lv


## The warmest of the three: what the story looks at.
func best_trust() -> int:
	return VISITORS.map(func(w: String) -> int: return trust_level(w)).max()


func add_trust(who: String, points: int) -> void:
	var before := trust_level(who)
	trust[who] = maxi(0, int(trust[who]) + points)
	var now := trust_level(who)
	if now != before:
		trust_changed.emit(who, now, now > before)


## How much of their speech the translator turns into Turkish (0 .. 3).
func word_level() -> int:
	return ["words_1", "words_2", "words_3"].filter(has_flag).size()


## What the visitors call the player.
func called() -> String:
	return player_name if player_name != "" else CharacterData.NO_NAME


# --- memories ------------------------------------------------------------------------------

## A humming stone was opened. The first one speaks right away; the later ones
## are quieter and wait for the reader in the laboratory.
func find_memory(id: String) -> void:
	if id == "" or memories.has(id):
		return
	memories[id] = "open" if memories.is_empty() else "found"
	memory_due = int(stats["cracked"]) + int(MEMORY_GAPS[mini(memories.size(), MEMORY_GAPS.size()) - 1])
	memory_changed.emit(id, memories[id])
	check_story()


func open_memory(id: String) -> bool:
	if memories.get(id, "") != "found" or not has_room("lab"):
		return false
	memories[id] = "open"
	memory_changed.emit(id, "open")
	check_story()
	return true


## Gives an opened memory back to its people: the largest step toward trust.
func give_memory(id: String, who: String) -> bool:
	if memories.get(id, "") != "open":
		return false
	memories[id] = "given"
	add_trust(who, 4)
	memory_changed.emit(id, "given")
	check_story()
	return true


func memories_with(status: Array) -> Array:
	return memories.keys().filter(func(id: String) -> bool: return memories[id] in status)


# --- story --------------------------------------------------------------------------------

## Finishes every step whose condition holds, in order, and hands out its gift.
func check_story() -> void:
	var changed := false
	while true:
		var step := StoryData.current(self)
		if step.is_empty() or not StoryData.is_done(step, self):
			break
		story_done.append(step["id"])
		StoryData.reward(step, self)
		changed = true
	if changed:
		if caller == "" and StoryData.waiting_visit(self) != "":
			var soon := maxf(STORY_GAP, GUEST_REST.x - (play_time - guest_left))
			visit_wait = minf(visit_wait, soon) if visit_wait > 2.0 else soon
		story_changed.emit()


func chapter() -> int:
	return StoryData.chapter(self)


## Somebody comes by now and then: whoever the story sends first, and between
## those one of the people already met. They wait at the door until it opens.
func _wait_for_visitors(delta: float) -> void:
	if caller != "":
		return
	visit_wait = maxf(0.0, visit_wait - delta)
	if visit_wait > 0.0:
		return
	caller = _next_caller()
	if caller == "":
		visit_wait = 2.0
	else:
		visitor_waiting.emit(true)


func _next_caller() -> String:
	var scene := StoryData.waiting_visit(self)
	if scene != "":
		return "story:" + scene
	var met: Array[String] = []
	for v in visits:
		for w: String in VisitData.SCENES.get(v, {"who": []})["who"]:
			if not w in met:
				met.append(w)
	if met.is_empty():
		return ""
	# the owner of an opened memory is a little more likely to come
	var pool := met.duplicate()
	for id in memories_with(["open"]):
		var owner: String = MemoryData.info(id)["owner"]
		if owner in met:
			if StoryData.current(self).get("id", "") == "geri_ver":
				return "talk:" + owner
			pool.append(owner)
	return "talk:" + pool[rng.randi_range(0, pool.size() - 1)]


## The waiting visitor as VisitStage wants it, {} when nobody is there.
func waiting() -> Dictionary:
	if caller == "":
		return {}
	var v := caller.get_slice(":", 1)
	return {"kind": "story", "id": v} if caller.begins_with("story:") else {"kind": "talk", "who": v}


## The door closed behind them.
func visit_over(v: Dictionary) -> void:
	caller = ""
	guest_left = play_time
	visit_wait = rng.randf_range(VISIT_GAP.x, VISIT_GAP.y)
	visitor_waiting.emit(false)
	if v["kind"] == "story":
		mark_visit(v["id"])
	else:
		stats["visits"] += 1
		if tea > 0:
			tea -= 1
			add_trust(v["who"], 1)
			notice.emit("Seranın çayı demlendi. %s fincanı iki eliyle tuttu." % VisitData.who(v["who"])["name"])
		_leave_list(v["who"])
	if StoryData.waiting_visit(self) != "":
		visit_wait = minf(visit_wait, rng.randf_range(GUEST_REST.x, GUEST_REST.y))


## The film outside is over: somebody was standing on the hill.
func saw_somebody() -> void:
	flags["saw_one"] = true
	check_story()


func mark_visit(id: String) -> void:
	if not id in visits:
		visits.append(id)
	stats["visits"] += 1
	check_story()


## What changes hands in a step of a visit (VisitData).
func apply_visit_step(step: Dictionary) -> void:
	if step.get("take", "") == "memory":
		drop_memory_geode()
	var give: Dictionary = step.get("give", {})
	if give.has("money"):
		add_money(int(give["money"]))
	if give.has("tool"):
		give_tool(give["tool"])
	if give.has("memory_geode"):
		add_memory_geode(give["memory_geode"])


## The player's answer in a visit: a promise kept or missed counts for
## everyone who heard it.
func answer(choice: Dictionary, listeners: Array) -> void:
	for w in listeners:
		add_trust(w, int(choice["trust"]))


func finish(how: String) -> void:
	ending = how
	check_story()


# --- saving ---------------------------------------------------------------------------------

const PLAIN := ["look", "player_name", "money", "powder", "play_time", "tutor", "tutor_from", "stones", "bin", "tools", "research", "flags", "orders", "order_wait", "guest_list", "list_wait", "gifts", "demand", "owed", "found",
	"energy", "air", "trust", "memories", "zone", "stats", "visits", "visit_wait", "guest_left", "caller", "drones", "parts", "laser_wait", "tea", "tea_wait", "memory_due", "said",
	"story_done", "ending"]


## The tutorial from its first card, whatever was done before.
func begin_tutor() -> void:
	tutor = 0
	for k: String in ["cracked", "caught", "sold"]:
		tutor_from[k] = int(stats[k])


func to_dict() -> Dictionary:
	var d := {"version": VERSION, "next_id": _next_id, "next_order": _next_order, "rng": str(rng.state)}
	for k in PLAIN:
		d[k] = get(k)
	d["bin"] = on_bench + bin
	if not aboard.is_empty():              # saved in flight: what is in the cage counts as brought home
		d["bin"] = on_bench + bin + aboard
		d["stats"] = stats.duplicate()
		d["stats"]["caught"] += aboard.size()
	d["rooms"] = rooms.keys().map(func(c: Vector2i) -> Array: return [c.x, c.y, rooms[c]])
	return d


## Reads a saved dictionary back (JSON turns whole numbers into floats and
## StringNames into Strings; both are put right here). Unknown keys are ignored
## and missing ones keep their start value, so older saves still open.
static func from_dict(d: Dictionary) -> GameState:
	var s := GameState.new()
	var l: Dictionary = d.get("look", {"who": d.get("character", "")})          # older saves named one of eight people
	s.look = CharacterData.look(String(l.get("who", "")), String(l.get("suit", "")))
	s.player_name = CharacterData.clean_name(String(d.get("player_name", "")))
	s.money = int(d.get("money", START_MONEY))
	for k in ["powder", "tea", "memory_due", "tutor"]:
		s.set(k, int(d.get(k, s.get(k))))
	for k in ["play_time", "order_wait", "list_wait", "energy", "air", "visit_wait", "guest_left", "laser_wait", "tea_wait"]:
		s.set(k, float(d.get(k, s.get(k))))
	for k in ["zone", "ending", "caller"]:
		s.set(k, String(d.get(k, s.get(k))))
	for k in ["tools", "research", "visits", "story_done", "said"]:
		var list: Array[String] = []
		for v in d.get(k, s.get(k)):
			list.append(String(v))
		s.set(k, list)
	for st in d.get("stones", []):
		s.stones.append({"id": int(st["id"]), "mineral": String(st["mineral"]), "quality": String(st["quality"]), "grams": int(st["grams"]),
			"polished": bool(st["polished"]), "clean": float(st.get("clean", 1.0)), "place": String(st["place"])})
	for g in d.get("bin", []):
		var rock := {"shell": String(g["shell"]), "dusty": bool(g["dusty"]), "grams": int(g["grams"]), "memory": String(g.get("memory", ""))}
		if g.has("whole"):                 # it was on the bench already (GeodeBench.info_of)
			rock["whole"] = float(g["whole"])
		if g.has("mineral"):
			rock["mineral"] = String(g["mineral"])
		s.bin.append(rock)
	for o in d.get("orders", []):
		s.orders.append(OrderBook.from_dict(o))
	s.guest_list = GuestList.from_dict(d.get("guest_list", {}))
	for g in d.get("gifts", []):
		if GiftData.GIFTS.has(String(g)):
			s.gifts.append(String(g))
	for m in d.get("demand", {}):
		s.demand[StringName(m)] = float(d["demand"][m])
	for m in d.get("found", {}):
		s.found[StringName(m)] = int(d["found"][m])
	if not d.has("found"):                 # an older save: what is on board, and what the cards took
		for st: Dictionary in s.stones:
			s.found[StringName(st["mineral"])] = int(s.found.get(StringName(st["mineral"]), 0)) + 1
		if int(d.get("stats", {}).get("cracked", 0)) >= 20:
			for m: StringName in [&"quartz", &"amethyst", &"citrine", &"rose_quartz", &"turquoise"]:
				s.found[m] = maxi(1, int(s.found.get(m, 0)))
	for m in d.get("owed", {}):
		s.owed[StringName(m)] = float(d["owed"][m])
	for f in d.get("flags", {}):
		s.flags[String(f)] = bool(d["flags"][f])
	for c in d.get("tutor_from", {}):
		s.tutor_from[String(c)] = int(d["tutor_from"][c])
	for w in d.get("trust", {}):
		s.trust[String(w)] = int(d["trust"][w])
	for m in d.get("memories", {}):
		s.memories[String(m)] = String(d["memories"][m])
	for k in d.get("stats", {}):
		s.stats[String(k)] = int(d["stats"][k])
	for r in d.get("rooms", []):
		s.rooms[Vector2i(int(r[0]), int(r[1]))] = String(r[2])
	for p in d.get("parts", []):
		if DroneData.PARTS.has(String(p)):
			s.parts.append(String(p))
	if d.has("drones"):
		s.drones.clear()
		for dr: Dictionary in d["drones"]:
			s.drones.append(DroneData.from_dict(dr))
	else:
		s._bring_drones()
	if "ise_gore" in s.story_done and not "ayak" in s.story_done:          # a save from before the loose bolt
		s.story_done.append("ayak")
		s.flags["saw_one"] = true
	var hums: Array[String] = []
	for g in s.bin:                        # an older save may hold a humming stone that is known already
		if s._hums(g) and (s.memories.has(g["memory"]) or g["memory"] in hums):
			g["shell"] = "standart_gri"
			g["memory"] = ""
		hums.append(g["memory"])
	s._next_id = int(d.get("next_id", 1))
	s._next_order = int(d.get("next_order", 1))
	if d.has("rng"):
		s.rng.state = String(d["rng"]).to_int()
	return s


## Saves from before the drone was flown by hand: what the beam and the old
## drones could do is mounted already, and the first repair counts as seen.
func _bring_drones() -> void:
	if "strong_beam" in research:
		drones[0]["parts"].append("wide_eye")
	if has_room("dron"):
		for i in 2 if has_flag("drone_two") else 1:
			var d := DroneData.fresh()
			d["parts"].append("pilot")
			if has_flag("careful_drone"):
				d["parts"].append("near_eye")
			d["auto"] = true
			d["trip"] = DRONE_TRIP
			drones.append(d)
	if "ise_gore" in story_done and not "topal_dron" in story_done:
		story_done.append("topal_dron")
		flags["repairs"] = true
