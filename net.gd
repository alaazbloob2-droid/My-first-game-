class_name Net
## net.gd - networking for HOST MATCH / JOIN MATCH over the plain internet.
##
## HOW IT WORKS (honest version):
##  - The HOST opens an ENet UDP port (7070) inside the game.
##  - With UPnP the host's game asks the home router to forward that port
##    automatically.
##  - A friend types the host's public internet address (shown on the host's
##    screen) and connects straight to it. No VPN, no rented server, no
##    accounts. On the same wifi you can also join the LAN address directly.
##
## Every peer is authoritative over its own soldier's position; the HOST is
## authoritative over all damage, deaths, score, flags and killstreaks.
## Everyone builds the same map from the same seed.

const PORT := 7070
const PORT_STR := "7070"
const MAX_PLAYERS := 8

# client -> host
const M_REG := 10     # [nick, pri, sec]
const M_HIT := 21     # [victim_pid, dmg, headshot, wid]

# host -> client (on join)
const M_INIT := 11    # [seed, map_id, mode_id, score_a, score_b, time_left, roster, flags]

# both directions / host broadcast
const M_STATE := 20   # unreliable [pid, px, py, pz, yaw, anim, wid, crouch, sprint]
const M_HP := 22      # unreliable [[pid, hp]...]
const M_KILL := 23    # [victim_pid, killer_pid, headshot, wid]
const M_SPAWN := 24   # [pid, px, py, pz, team, nick]
const M_FEED := 25    # [kind, text]
const M_SCORE := 26   # [score_a, score_b, time_left]
const M_EVENT := 27   # [kind, a, b, c, d]
const M_SHOT := 28    # unreliable [pid, from, to, wid]
const M_GRENADE := 29 # [pid, from, dir, power]
const M_LEAVE := 30   # [pid]

# M_EVENT kinds (a,b,c,d payload)
const EV_UAV := 1        # a=team, b=duration
const EV_STRIKE := 2     # a=team, b=x, c=y, d=z
const EV_HELI := 3       # a=team, b=duration
const EV_STREAK := 4     # a=pid, b=streak index
const EV_FLAG := 5       # a=owner list packed, b=progress packed, c=cap pid team
const EV_AMMO := 6       # a=pid
const EV_MATCHEND := 7   # a=winning team (-1 ffa winner pid), b=c
const EV_EXPLODE := 8    # a=x, b=y, c=z (visual only on clients)

static func upnp() -> Array:
	# returns [ok, external_ip, fail_reason]
	var out := [false, "", ""]
	if not ClassDB.class_exists("UPnP"):
		out[2] = "no UPnP in this build"
		return out
	var u = null
	if ClassDB.can_instantiate("UPnP"):
		u = ClassDB.instantiate("UPnP")
	if u == null or not u.has_method("discover"):
		out[2] = "no UPnP in this build"
		return out
	u.discover()
	var gw = null
	if u.has_method("get_gateway"):
		gw = u.get_gateway()
	if gw == null:
		out[2] = "router has no UPnP"
		return out
	gw.add_port_mapping(PORT, PORT, "low_poly_warfare", "UDP")
	var ip := ""
	if u.has_method("query_external_address"):
		ip = str(u.query_external_address())
	if ip == "":
		out[2] = "router refused the mapping"
		return out
	out[0] = true
	out[1] = ip
	return out

static func local_addresses() -> String:
	var ips: Array[String] = []
	for ip in IP.get_local_addresses():
		var s := str(ip)
		if s.begins_with("192.168.") or s.begins_with("10.") or s.begins_with("172."):
			ips.append(s)
	return ", ".join(ips)
