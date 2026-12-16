#!/usr/bin/env python3
"""Generates LoungeKit's bundled JSON data (airports, lounges, rules, programs, carriers).

The data is hand-curated. Every lounge and rule records its sources, a confidence level and the
date it was last checked. Walking times are hand estimates from public terminal maps and are
marked low confidence until they are timed on real trips.

Run: python3 tools/build_data.py   (writes LoungeKit/Sources/LoungeKit/Resources/*.json)
"""
import json, os

OUT = os.path.join(os.path.dirname(__file__), "..", "LoungeKit", "Sources", "LoungeKit", "Resources")
VERIFIED = "2026-12-16"

S = {
    "amex_network": {"title": "Amex: Centurion Lounge network", "url": "https://www.americanexpress.com/en-us/travel/lounges/centurion-network"},
    "tpg_plat": {"title": "The Points Guy: Amex Platinum lounge access", "url": "https://thepointsguy.com/guide/american-express-platinum-lounge-access/"},
    "up_sfo": {"title": "Upgraded Points: SFO lounges", "url": "https://upgradedpoints.com/travel/airports/san-francisco-sfo-airport-lounges/"},
    "up_jfk": {"title": "Upgraded Points: JFK lounges", "url": "https://upgradedpoints.com/travel/airports/new-york-jfk-airport-lounges/"},
    "up_lga": {"title": "Upgraded Points: LGA lounges", "url": "https://upgradedpoints.com/travel/airports/laguardia-lga-airport-lounges/"},
    "up_ewr": {"title": "Upgraded Points: EWR lounges", "url": "https://upgradedpoints.com/travel/airports/newark-liberty-ewr-airport-lounges/"},
    "up_ord": {"title": "Upgraded Points: ORD lounges", "url": "https://upgradedpoints.com/travel/airports/chicago-ord-airport-lounges/"},
    "up_den": {"title": "Upgraded Points: DEN lounges", "url": "https://upgradedpoints.com/travel/airports/denver-den-airport-lounges/"},
    "up_slc": {"title": "Upgraded Points: SLC lounges", "url": "https://upgradedpoints.com/travel/airports/salt-lake-slc-airport-lounges/"},
    "up_lax": {"title": "Upgraded Points: LAX lounges", "url": "https://upgradedpoints.com/travel/airports/los-angeles-lax-airport-lounges/"},
    "up_pp": {"title": "Upgraded Points: Priority Pass US lounge list", "url": "https://upgradedpoints.com/travel/airports/priority-pass-guide/"},
}
def src(*keys): return [S[k] for k in keys]

def gates(prefix, lo, hi): return {"prefix": prefix, "from": lo, "to": hi}

# ---------------------------------------------------------------- carriers
CARRIERS = [
    ("DL", "Delta Air Lines", "skyteam"), ("AF", "Air France", "skyteam"), ("KL", "KLM", "skyteam"),
    ("KE", "Korean Air", "skyteam"), ("VS", "Virgin Atlantic", "skyteam"), ("CI", "China Airlines", "skyteam"),
    ("AM", "Aeromexico", "skyteam"), ("SK", "SAS", "skyteam"),
    ("UA", "United Airlines", "star"), ("AC", "Air Canada", "star"), ("LH", "Lufthansa", "star"),
    ("NH", "ANA", "star"), ("LX", "SWISS", "star"), ("TK", "Turkish Airlines", "star"),
    ("AI", "Air India", "star"), ("LO", "LOT Polish", "star"), ("SQ", "Singapore Airlines", "star"),
    ("AA", "American Airlines", "oneworld"), ("BA", "British Airways", "oneworld"), ("AS", "Alaska Airlines", "oneworld"),
    ("CX", "Cathay Pacific", "oneworld"), ("JL", "Japan Airlines", "oneworld"), ("QR", "Qatar Airways", "oneworld"),
    ("IB", "Iberia", "oneworld"), ("QF", "Qantas", "oneworld"),
    ("B6", "JetBlue", None), ("WN", "Southwest", None), ("F9", "Frontier", None), ("NK", "Spirit", None),
    ("EK", "Emirates", None), ("EI", "Aer Lingus", None), ("HA", "Hawaiian Airlines", None),
]

# ---------------------------------------------------------------- programs
P = []
def prog(id, name, cat, issuer=None, includes=None, airline=None, notes=None):
    d = {"id": id, "name": name, "category": cat}
    if issuer: d["issuer"] = issuer
    if includes: d["includes"] = includes
    if airline: d["airline"] = airline
    if notes: d["notes"] = notes
    P.append(d)

prog("amex_platinum", "The Platinum Card", "creditCard", "American Express", ["priority_pass_select_amex"],
     notes="Centurion, Priority Pass Select (lounges only), Delta Sky Club on Delta flights, Escape, Plaza Premium.")
prog("amex_business_platinum", "The Business Platinum Card", "creditCard", "American Express", ["priority_pass_select_amex"])
prog("amex_centurion_card", "Centurion Card", "creditCard", "American Express", ["priority_pass_select_amex"])
prog("delta_reserve", "Delta SkyMiles Reserve", "creditCard", "American Express")
prog("chase_sapphire_reserve", "Chase Sapphire Reserve", "creditCard", "Chase", ["priority_pass_select_chase"])
prog("capital_one_venture_x", "Capital One Venture X", "creditCard", "Capital One", ["priority_pass_select_c1"])
prog("citi_aa_executive", "Citi AAdvantage Executive", "creditCard", "Citi", ["aa_admirals_member"])
prog("united_club_card", "United Club Infinite / Club Card", "creditCard", "Chase", ["united_club_member"])
prog("priority_pass_select", "Priority Pass Select (paid)", "loungeNetwork", "Priority Pass")
prog("priority_pass_prestige", "Priority Pass Prestige (paid)", "loungeNetwork", "Priority Pass")
prog("priority_pass_select_amex", "Priority Pass Select via Amex", "loungeNetwork", "Priority Pass",
     notes="Lounges only. Restaurants, spas and some experiences are excluded for Amex members.")
prog("priority_pass_select_chase", "Priority Pass via Chase", "loungeNetwork", "Priority Pass")
prog("priority_pass_select_c1", "Priority Pass via Capital One", "loungeNetwork", "Priority Pass")
prog("delta_sky_club_member", "Delta Sky Club membership", "airlineMembership", airline="DL")
prog("united_club_member", "United Club membership", "airlineMembership", airline="UA")
prog("aa_admirals_member", "Admirals Club membership", "airlineMembership", airline="AA")
for lvl, inc in [("silver", None), ("gold", ["skyteam_elite_plus"]), ("platinum", ["skyteam_elite_plus"]), ("diamond", ["skyteam_elite_plus"])]:
    prog(f"delta_medallion_{lvl}", f"Delta Medallion {lvl.title()}", "airlineStatus", includes=inc, airline="DL")
for lvl, inc in [("silver", None), ("gold", ["star_alliance_gold"]), ("platinum", ["star_alliance_gold"]), ("1k", ["star_alliance_gold"])]:
    prog(f"united_premier_{lvl}", f"United Premier {lvl.upper() if lvl=='1k' else lvl.title()}", "airlineStatus", includes=inc, airline="UA")
for lvl, name, inc in [("gold", "Gold", None), ("platinum", "Platinum", ["oneworld_sapphire"]),
                       ("platinum_pro", "Platinum Pro", ["oneworld_sapphire"]), ("executive_platinum", "Executive Platinum", ["oneworld_emerald"])]:
    prog(f"aa_{lvl}", f"AAdvantage {name}", "airlineStatus", includes=inc, airline="AA")
prog("skyteam_elite_plus", "SkyTeam Elite Plus", "allianceStatus")
prog("star_alliance_gold", "Star Alliance Gold", "allianceStatus")
prog("oneworld_sapphire", "oneworld Sapphire", "allianceStatus")
prog("oneworld_emerald", "oneworld Emerald", "allianceStatus", includes=["oneworld_sapphire"])

# ---------------------------------------------------------------- access rules
R = []
def rule(id, network, granted, label, conf, sources, **kw):
    d = {"id": id, "network": network, "grantedBy": granted, "label": label,
         "confidence": conf, "lastVerified": VERIFIED, "sources": sources}
    d.update({k: v for k, v in kw.items() if v is not None})
    R.append(d)

CENT_WIN = {"beforeDepartureMinutes": 180, "connectionMinutes": 300, "arrivalAllowed": False}
rule("centurion_platinum", "centurion", ["amex_platinum", "amex_business_platinum"], "Amex Platinum", "high",
     src("amex_network", "up_lga"), window=CENT_WIN,
     guests={"maxGuests": 2, "freeGuests": 0, "adultFeeUSD": 50, "childFeeUSD": 30,
             "note": "Guests must be on your flight. Personal Platinum gets 2 free guests after $75k annual spend."},
     notes="Same-day confirmed boarding pass, any airline.")
rule("centurion_card", "centurion", ["amex_centurion_card"], "Amex Centurion", "medium", src("amex_network", "up_lga"),
     window=CENT_WIN, guests={"maxGuests": 2, "freeGuests": 2})
rule("centurion_delta_reserve", "centurion", ["delta_reserve"], "Delta Reserve", "medium", src("amex_network", "up_ewr"),
     window=CENT_WIN, flight={"marketedOrOperatedBy": ["DL"]},
     guests={"maxGuests": 2, "adultFeeUSD": 50, "childFeeUSD": 30},
     notes="Sources disagree on whether a Delta flight is required; treated as required.")

PP_WIN = {"beforeDepartureMinutes": 180}
rule("pp_amex", "priority_pass", ["priority_pass_select_amex"], "Priority Pass (Amex)", "medium", src("tpg_plat", "up_pp"),
     window=PP_WIN, guests={"maxGuests": 2, "freeGuests": 2},
     notes="Lounges only. Most lounges cap entry at 3 hours before departure and may refuse entry when full.")
rule("pp_chase", "priority_pass", ["priority_pass_select_chase"], "Priority Pass (Chase)", "medium", src("up_pp"),
     window=PP_WIN, guests={"maxGuests": 2, "freeGuests": 2})
rule("pp_c1", "priority_pass", ["priority_pass_select_c1"], "Priority Pass (Capital One)", "medium", src("up_pp"),
     window=PP_WIN, guests={"note": "Guest rules for Capital One Priority Pass changed in 2026; check your account."})
rule("pp_paid", "priority_pass", ["priority_pass_select", "priority_pass_prestige"], "Priority Pass", "medium", src("up_pp"),
     window=PP_WIN, guests={"note": "Guest fees depend on your plan."})

rule("skyclub_platinum", "delta_sky_club", ["amex_platinum", "amex_business_platinum", "amex_centurion_card"], "Amex Platinum",
     "medium", src("tpg_plat", "up_jfk"), window={"beforeDepartureMinutes": 180},
     flight={"marketedOrOperatedBy": ["DL"], "excludeBasicEconomy": True},
     visitLimit={"visits": 10, "period": "per Feb–Jan year (unlimited after $75k spend)"},
     guests={"adultFeeUSD": 50})
rule("skyclub_reserve", "delta_sky_club", ["delta_reserve"], "Delta Reserve", "medium", src("up_lga"),
     window={"beforeDepartureMinutes": 180}, flight={"marketedOrOperatedBy": ["DL"], "excludeBasicEconomy": True},
     visitLimit={"visits": 15, "period": "per year"})
rule("skyclub_member", "delta_sky_club", ["delta_sky_club_member"], "Sky Club membership", "medium", src("up_slc"),
     flight={"marketedOrOperatedBy": ["DL"]})
rule("skyclub_elite_plus", "delta_sky_club", ["skyteam_elite_plus"], "SkyTeam Elite Plus", "medium", src("up_slc"),
     flight={"alliances": ["skyteam"], "internationalOnly": True})
rule("skyclub_premium_cabin", "delta_sky_club", [], "Delta One / SkyTeam premium cabin", "medium", src("up_slc"),
     flight={"alliances": ["skyteam"], "minimumCabin": "business", "internationalOnly": True},
     notes="Applies to anyone flying in the cabin; no program needed.")

rule("united_club_member", "united_club", ["united_club_member"], "United Club membership", "medium", src("up_ord"),
     flight={"alliances": ["star"]})
rule("united_club_star_gold", "united_club", ["star_alliance_gold"], "Star Alliance Gold", "medium", src("up_lga"),
     flight={"alliances": ["star"], "internationalOnly": True})
rule("united_club_premium_cabin", "united_club", [], "Star Alliance international premium cabin", "medium", src("up_sfo"),
     flight={"alliances": ["star"], "minimumCabin": "business", "internationalOnly": True})

rule("admirals_member", "admirals_club", ["aa_admirals_member"], "Admirals Club membership", "medium", src("up_ord"),
     flight={"alliances": ["oneworld"]})
rule("admirals_oneworld_status", "admirals_club", ["oneworld_sapphire"], "oneworld Sapphire/Emerald", "medium", src("up_lga"),
     flight={"alliances": ["oneworld"], "internationalOnly": True})

rule("chase_sapphire_csr", "chase_sapphire", ["chase_sapphire_reserve"], "Chase Sapphire Reserve", "medium", src("up_jfk"),
     window={"beforeDepartureMinutes": 180}, guests={"maxGuests": 2, "freeGuests": 2, "adultFeeUSD": 27},
     notes="Amex Priority Pass no longer works at Chase Sapphire Lounges (Aug 2026, medium confidence).")
rule("capital_one_vx", "capital_one", ["capital_one_venture_x"], "Capital One Venture X", "medium", src("up_jfk"),
     window={"beforeDepartureMinutes": 180}, guests={"adultFeeUSD": 45, "childFeeUSD": 25})
rule("escape_platinum", "escape", ["amex_platinum", "amex_business_platinum"], "Amex Platinum", "medium", src("tpg_plat"),
     guests={"maxGuests": 2, "freeGuests": 2}, notes="Name on boarding pass must match; flight booked on a US Amex card.")
rule("plaza_premium_platinum", "plaza_premium", ["amex_platinum", "amex_business_platinum"], "Amex Platinum", "medium",
     src("tpg_plat"), guests={"maxGuests": 2, "freeGuests": 2}, notes="Selected locations only.")

# ---------------------------------------------------------------- airports and lounges
AIRPORTS, LOUNGES = [], []

# Rough terminal-area centers (airport reference points), used to aim the map. Node pins come later,
# checked against the Mapbox indoor map, so nodes carry no coordinates yet.
CENTERS = {
    "SFO": (37.6155, -122.3900), "ORD": (41.9786, -87.9048), "EWR": (40.6895, -74.1745),
    "JFK": (40.6413, -73.7781), "LGA": (40.7740, -73.8720), "SLC": (40.7884, -111.9778),
    "DEN": (39.8493, -104.6738), "LAX": (33.9425, -118.4081),
}

import csv, os, re
OSM = {}
with open(os.path.join(os.path.dirname(__file__), "osm", "gates_lounges.csv")) as fh:
    for row in csv.DictReader(fh):
        OSM.setdefault(row["airport"], []).append(row)

def split_gate_names(raw):
    """'M14/15' -> M14, M15; 'A1;A2' -> A1, A2; 'G11-G12' / 'B22-24' -> each gate; '3 A-B' -> 3A."""
    raw = raw.strip().replace(" ", "")
    m = re.fullmatch(r"([A-Za-z]*)(\d+)-([A-Za-z]*)(\d+)", raw)
    if m and (not m.group(3) or m.group(3).upper() == m.group(1).upper()) and 0 < int(m.group(4)) - int(m.group(2)) <= 6:
        return [f"{m.group(1).upper()}{n}" for n in range(int(m.group(2)), int(m.group(4)) + 1)]
    parts = [p for p in re.split(r"[;/,]", raw) if p]
    prefix = re.match(r"[A-Za-z]*", parts[0]).group(0).upper() if parts else ""
    out = []
    for p in parts:
        p = re.sub(r"-.*$", "", p)          # "3A-B" -> "3A"
        out.append(p.upper() if re.match(r"[A-Za-z]", p) else (prefix + p if prefix else p))
    return out

def osm_features(code):
    feats = []
    for r in OSM.get(code, []):
        level = int(r["level"]) if r["level"] else None
        coord = {"lat": float(r["lat"]), "lon": float(r["lon"])}
        names = split_gate_names(r["name"]) if r["kind"] == "gate" else [r["name"]]
        for n in names:
            f = {"kind": r["kind"], "name": n, "coordinate": coord, "source": "OpenStreetMap"}
            if level is not None: f["level"] = level
            feats.append(f)
    return feats

def airport(code, name, tz, nodes, edges, notes=None):
    lat, lon = CENTERS[code]
    AIRPORTS.append({"code": code, "name": name, "timeZone": tz, "nodes": nodes, "edges": edges,
                     "center": {"lat": lat, "lon": lon}, "features": osm_features(code),
                     "walkingConfidence": "low", "notes": notes or
                     "Walking times are hand estimates from public terminal maps; not yet timed on real trips."})

def node(id, name, kind, terminal, g=None, level=None):
    d = {"id": id, "name": name, "kind": kind, "terminal": terminal}
    if g: d["gates"] = g if isinstance(g, list) else [g]
    return d

def edge(a, b, minutes, kind="walk", note=None):
    d = {"from": a, "to": b, "minutes": minutes, "kind": kind}
    if note: d["note"] = note
    return d

def lounge(id, airport, name, networks, terminal, node_id, location, hours, conf, sources, status="open", **kw):
    d = {"id": id, "airport": airport, "name": name, "networks": networks, "terminal": terminal, "node": node_id,
         "locationText": location, "status": status, "confidence": conf, "lastVerified": VERIFIED, "sources": sources}
    if hours is not None: d["hours"] = hours
    d.update({k: v for k, v in kw.items() if v is not None})
    LOUNGES.append(d)

def daily(o, c): return [{"open": o, "close": c}]

# Amenity lists use the labels the Amex lounge finder shows. "amex_*" sources were read on the
# Amex Platinum lounge pages; SKY_CLUB is the set shown on the Sky Club pages we checked.
S["amex_sfo_cent"] = {"title": "Amex: Centurion Lounge SFO (temporary)", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/SFO/The-Centurion-Lounge---Temporary-Location-Terminal-2-Concourse-D-rUJ5NvGkPK/"}
S["amex_jfk_cent"] = {"title": "Amex: Centurion Lounge JFK", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/JFK/The-Centurion-Lounge-Terminal-4-ErTeaB28Ky/"}
S["amex_lga_cent"] = {"title": "Amex: Centurion Lounge LGA", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/LGA/The-Centurion-Lounge-Terminal-B-rALz196t39/"}
S["amex_den_cent"] = {"title": "Amex: Centurion Lounge DEN", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/DEN/The-Centurion-Lounge-Concourse-C-Y0gab269l3/"}
S["amex_slc_cent"] = {"title": "Amex: Centurion Lounge SLC", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/SLC/The-Centurion-Lounge-Concourse-B-QwpjoOEs8k/"}
S["amex_lax_cent"] = {"title": "Amex: Centurion Lounge LAX", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/LAX/The-Centurion-Lounge-Tom-Bradley-International-Terminal-TBIT--4ZPl4dXooC/"}
S["amex_sfo_sky"] = {"title": "Amex: Delta Sky Club SFO", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/SFO/Delta-Sky-Club-Terminal-1-Concourse-C-GSQPSOMxwi/"}
S["amex_jfk_sky_a"] = {"title": "Amex: Delta Sky Club JFK Concourse A", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/JFK/Delta-Sky-Club-Concourse-A-Terminal-4-rJA1sHidHA/"}
S["amex_lga_sky"] = {"title": "Amex: Delta Sky Club LGA", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/LGA/Delta-Sky-Club-Terminal-C-o34kmKXChU/"}
S["amex_ord_wingtips"] = {"title": "Amex: Wingtips Lounge ORD", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/ORD/Wingtips-Lounge-Terminal-5-Concourse-M-veClq5QxTk/"}
S["amex_ord_af"] = {"title": "Amex: Air France Lounge ORD", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/ORD/Air-France-Lounge-Terminal-5-FCbySjqN0m/"}
S["amex_sfo_club"] = {"title": "Amex: The Club SFO", "url": "https://www.americanexpress.com/en-us/travel/lounges/the-platinum-card/SFO/The-Club-SFO-Terminal-1-Concourse-B-57pOEVn4m7/"}

CENTURION = ["Premium Food", "Spirits & Liquor", "Beer & Wine", "Showers", "Wi-Fi", "TVs", "Flight Monitors", "Printers & Copiers"]
SKY_CLUB = ["Premium Food", "Spirits & Liquor (charges apply)", "Beer & Wine", "Wi-Fi", "TVs", "Flight Monitors", "Printers & Copiers"]

def amen(items, food, conf, note=None):
    d = {"items": items, "food": food, "confidence": conf}
    if note: d["note"] = note
    return d

AMENITIES = {
    "sfo_centurion_t2": amen([x for x in CENTURION if x != "Printers & Copiers"], "premium", "high", "Right after security near Compass Books and Napa Farms Market."),
    "jfk_centurion": amen(CENTURION + ["Private Rooms"], "premium", "high", "Two bars, a speakeasy and a Blue Roast coffee bar."),
    "lga_centurion": amen(CENTURION, "premium", "high", "Curated cocktails and locally inspired food."),
    "den_centurion": amen(CENTURION + ["Children's Rooms"], "premium", "high"),
    "slc_centurion": amen(CENTURION, "premium", "high", "Blue Roast coffee bar and a year-round terrace."),
    "lax_centurion": amen(CENTURION + ["Children's Rooms"], "premium", "high", "Family room for kids."),
    "sfo_sky_club": amen(["Premium Food (charges apply)", "Spirits & Liquor", "Beer & Wine", "Showers", "Wi-Fi", "TVs", "Flight Monitors", "Printers & Copiers"], "premium", "high"),
    "jfk_sky_club_a": amen(SKY_CLUB, "premium", "high"),
    "jfk_sky_club_b": amen(SKY_CLUB, "premium", "medium", "Assumed the same as Concourse A; not checked."),
    "lga_sky_club": amen(SKY_CLUB, "premium", "high"),
    "ewr_sky_club": amen(SKY_CLUB, "premium", "medium", "Assumed from other Sky Clubs; not checked."),
    "ord_sky_club": amen(SKY_CLUB, "premium", "medium", "Assumed from other Sky Clubs; not checked."),
    "den_sky_club": amen(SKY_CLUB, "premium", "medium", "Assumed from other Sky Clubs; not checked."),
    "slc_sky_club_a": amen(SKY_CLUB, "premium", "medium", "Assumed from other Sky Clubs; not checked."),
    "slc_sky_club_b": amen(SKY_CLUB, "premium", "medium", "Assumed from other Sky Clubs; not checked."),
    "lax_sky_club": amen(SKY_CLUB, "premium", "medium", "Assumed from other Sky Clubs; not checked."),
    "sfo_club_sfo": amen(["Premium Food", "Spirits & Liquor", "Beer & Wine", "Showers (charges apply)", "Children's Rooms", "Wi-Fi", "TVs", "Flight Monitors"], "premium", "high", "Showers are booked and paid at the desk."),
    "ord_air_france": amen(["Spirits & Liquor", "Beer & Wine", "Showers", "Wi-Fi", "TVs", "Flight Monitors"], "unknown", "high", "Smart casual dress."),
    "ord_wingtips": amen(["Spirits & Liquor", "Beer & Wine", "Wi-Fi", "TVs"], "unknown", "high"),
    "ewr_minute_suites": amen(["Private suite", "Daybed", "Wi-Fi"], "snacks", "low"),
    "slc_minute_suites": amen(["Private suite", "Daybed", "Wi-Fi"], "snacks", "low"),
}
EXTRA_SOURCES = {
    "sfo_centurion_t2": ["amex_sfo_cent"], "jfk_centurion": ["amex_jfk_cent"], "lga_centurion": ["amex_lga_cent"],
    "den_centurion": ["amex_den_cent"], "slc_centurion": ["amex_slc_cent"], "lax_centurion": ["amex_lax_cent"],
    "sfo_sky_club": ["amex_sfo_sky"], "jfk_sky_club_a": ["amex_jfk_sky_a"], "lga_sky_club": ["amex_lga_sky"],
    "sfo_club_sfo": ["amex_sfo_club"], "ord_air_france": ["amex_ord_af"], "ord_wingtips": ["amex_ord_wingtips"],
}

# ---- SFO
airport("SFO", "San Francisco International", "America/Los_Angeles", [
    node("sfo_chk_t1", "Harvey Milk Terminal 1 security", "checkpoint", "1"),
    node("sfo_b_low", "Gates B1–B9", "gates", "1", gates("B", 1, 9)),
    node("sfo_b_high", "Gates B10–B27", "gates", "1", gates("B", 10, 27)),
    node("sfo_c", "Gates C1–C11", "gates", "1", gates("C", 1, 11)),
    node("sfo_chk_t2", "Terminal 2 security", "checkpoint", "2"),
    node("sfo_d_low", "Gates D1–D9", "gates", "2", gates("D", 1, 9)),
    node("sfo_d_high", "Gates D10–D20", "gates", "2", gates("D", 10, 20)),
    node("sfo_chk_t3e", "Terminal 3 security (Boarding Area E)", "checkpoint", "3"),
    node("sfo_e", "Gates E1–E13", "gates", "3", gates("E", 1, 13)),
    node("sfo_chk_t3f", "Terminal 3 security (Boarding Area F)", "checkpoint", "3"),
    node("sfo_f_low", "Gates F1–F10", "gates", "3", gates("F", 1, 10)),
    node("sfo_f_high", "Gates F11–F22", "gates", "3", gates("F", 11, 22)),
    node("sfo_chk_a", "International Terminal security (A)", "checkpoint", "I"),
    node("sfo_a", "Gates A1–A15", "gates", "I", gates("A", 1, 15)),
    node("sfo_chk_g", "International Terminal security (G)", "checkpoint", "I"),
    node("sfo_g", "Gates G1–G14", "gates", "I", gates("G", 1, 14)),
    node("sfo_l_centurion", "Centurion Lounge (temporary)", "lounge", "2"),
    node("sfo_l_clubsfo", "The Club SFO", "lounge", "1"),
    node("sfo_l_skyclub", "Delta Sky Club", "lounge", "1"),
    node("sfo_l_admirals", "Admirals Club", "lounge", "1"),
    node("sfo_l_ggl", "Golden Gate Lounge", "lounge", "I"),
    node("sfo_l_virgin", "Virgin Atlantic Clubhouse", "lounge", "I"),
    node("sfo_l_china", "China Airlines Lounge", "lounge", "I"),
    node("sfo_l_uc_e", "United Club (E)", "lounge", "3"),
    node("sfo_l_uc_f", "United Club (F)", "lounge", "3"),
    node("sfo_l_uc_g", "United Club (G)", "lounge", "I"),
], [
    edge("sfo_chk_t1", "sfo_b_low", 3), edge("sfo_b_low", "sfo_b_high", 6), edge("sfo_chk_t1", "sfo_c", 4),
    edge("sfo_c", "sfo_d_low", 6, note="Use the airside connector between Terminal 1 and Terminal 2"),
    edge("sfo_chk_t2", "sfo_d_low", 2), edge("sfo_chk_t2", "sfo_d_high", 3), edge("sfo_d_low", "sfo_d_high", 4),
    edge("sfo_d_low", "sfo_e", 8, note="Use the airside connector between Terminal 2 and Terminal 3"),
    edge("sfo_chk_t3e", "sfo_e", 2), edge("sfo_e", "sfo_f_low", 6), edge("sfo_chk_t3f", "sfo_f_low", 2),
    edge("sfo_f_low", "sfo_f_high", 5),
    edge("sfo_f_high", "sfo_g", 8, note="Use the airside connector between Terminal 3 and International G"),
    edge("sfo_chk_g", "sfo_g", 2), edge("sfo_chk_a", "sfo_a", 2),
    edge("sfo_b_high", "sfo_a", 8, note="Use the airside connector between Terminal 1 and International A"),
    edge("sfo_l_centurion", "sfo_d_high", 2, note="Near gate D12"),
    edge("sfo_l_clubsfo", "sfo_b_low", 1, note="Just before gate B4"),
    edge("sfo_l_skyclub", "sfo_c", 2, note="Near gate C3, level 2"),
    edge("sfo_l_admirals", "sfo_b_high", 2, note="Near gate B13"),
    edge("sfo_l_ggl", "sfo_a", 3, note="Level 4, first left after security"),
    edge("sfo_l_virgin", "sfo_a", 3, note="Level 5, left after security, take the elevator"),
    edge("sfo_l_china", "sfo_a", 2, note="Level 4 near gate A1"),
    edge("sfo_l_uc_e", "sfo_e", 2, note="Mezzanine near gate E4"),
    edge("sfo_l_uc_f", "sfo_f_high", 1, note="Near gate F11"),
    edge("sfo_l_uc_g", "sfo_g", 2, note="Between gates G6 and G9"),
])
lounge("sfo_centurion_t2", "SFO", "The Centurion Lounge (temporary)", ["centurion"], "2", "sfo_l_centurion",
       "Terminal 2, Boarding Area D, near gate D12, after security", daily("05:00", "23:00"), "medium", src("amex_network", "up_sfo"),
       notes="Temporary while the Terminal 3 Centurion is closed for renovation (through 2027).")
lounge("sfo_centurion_t3", "SFO", "The Centurion Lounge (Terminal 3)", ["centurion"], "3", "sfo_l_uc_e",
       "Terminal 3, Boarding Area E", None, "medium", src("up_sfo"), status="temporarilyClosed",
       notes="Closed through 2027 for the Terminal 3 modernization.")
lounge("sfo_club_sfo", "SFO", "The Club SFO", ["priority_pass"], "1", "sfo_l_clubsfo",
       "Harvey Milk Terminal 1, airside, just before gate B4", daily("04:30", "23:30"), "medium", src("up_sfo", "up_pp"),
       conditions={"maxStayMinutes": 180, "maxMinutesBeforeDeparture": 150})
lounge("sfo_golden_gate", "SFO", "Golden Gate Lounge", ["priority_pass"], "I", "sfo_l_ggl",
       "International Terminal A, level 4, first left after security", daily("07:00", "23:30"), "medium", src("up_sfo", "up_pp"),
       conditions={"departureGatePrefixes": ["A"], "maxStayMinutes": 180},
       restrictedWindows=[{"network": "priority_pass", "from": "11:00", "to": "13:00", "note": "May be restricted"},
                          {"network": "priority_pass", "from": "17:00", "to": "22:30", "note": "May be restricted"}],
       notes="Only for passengers departing from Boarding Area A.")
lounge("sfo_virgin_clubhouse", "SFO", "Virgin Atlantic Clubhouse", ["priority_pass"], "I", "sfo_l_virgin",
       "International Terminal A, level 5, left after security", [{"open": "09:00", "close": "12:00"}, {"open": "21:30", "close": "23:30"}],
       "low", src("up_pp", "up_sfo"), conditions={"maxStayMinutes": 180},
       notes="Priority Pass hours are limited and sources disagree; check before going.")
lounge("sfo_china_airlines", "SFO", "China Airlines Dynasty Lounge", ["priority_pass"], "I", "sfo_l_china",
       "International Terminal A, level 4 near gate A1", daily("09:00", "23:00"), "low", src("up_pp"),
       conditions={"maxStayMinutes": 180})
lounge("sfo_sky_club", "SFO", "Delta Sky Club", ["delta_sky_club"], "1", "sfo_l_skyclub",
       "Harvey Milk Terminal 1, Concourse C: right after security, on the left near gate C3", daily("04:30", "00:00"), "medium", src("up_sfo"))
lounge("sfo_admirals_b", "SFO", "Admirals Club", ["admirals_club"], "1", "sfo_l_admirals",
       "Harvey Milk Terminal 1, near gate B13", daily("04:30", "23:30"), "medium", src("up_sfo"))
lounge("sfo_united_club_e", "SFO", "United Club (Concourse E)", ["united_club"], "3", "sfo_l_uc_e",
       "Terminal 3, Concourse E mezzanine near gate E4", daily("05:00", "23:00"), "medium", src("up_sfo"))
lounge("sfo_united_club_f", "SFO", "United Club (Concourse F)", ["united_club"], "3", "sfo_l_uc_f",
       "Terminal 3, near gate F11", daily("05:00", "00:00"), "medium", src("up_sfo"))
lounge("sfo_united_club_g", "SFO", "United Club (International G)", ["united_club"], "I", "sfo_l_uc_g",
       "International Terminal G, between gates G6 and G9", daily("07:00", "01:15"), "medium", src("up_sfo"))

# ---- JFK
airport("JFK", "New York John F. Kennedy", "America/New_York", [
    node("jfk_chk_t4", "Terminal 4 security", "checkpoint", "4"),
    node("jfk_t4_hall", "Terminal 4 retail hall", "hall", "4"),
    node("jfk_t4_a", "Gates A2–A12", "gates", "4", gates("A", 2, 12)),
    node("jfk_t4_b_low", "Gates B20–B39", "gates", "4", gates("B", 20, 39)),
    node("jfk_t4_b_high", "Gates B40–B55", "gates", "4", gates("B", 40, 55)),
    node("jfk_chk_t1", "Terminal 1 security", "checkpoint", "1"),
    node("jfk_t1_gates", "Terminal 1 gates 1–11", "gates", "1", gates("", 1, 11)),
    node("jfk_chk_t8", "Terminal 8 security", "checkpoint", "8"),
    node("jfk_t8_b", "Terminal 8 gates 1–16", "gates", "8", gates("", 1, 16)),
    node("jfk_t8_c", "Terminal 8 gates 31–47", "gates", "8", gates("", 31, 47)),
    node("jfk_chk_t5", "Terminal 5 security", "checkpoint", "5"),
    node("jfk_t5_gates", "Terminal 5 gates 1–30", "gates", "5", gates("", 1, 30)),
    node("jfk_l_centurion", "Centurion Lounge", "lounge", "4"),
    node("jfk_l_sapphire", "Chase Sapphire Lounge", "lounge", "4"),
    node("jfk_l_c1", "Capital One Lounge", "lounge", "4"),
    node("jfk_l_hellosky", "HelloSky", "lounge", "4"),
    node("jfk_l_virgin", "Virgin Atlantic Clubhouse", "lounge", "4"),
    node("jfk_l_sky_a", "Delta Sky Club (A)", "lounge", "4"),
    node("jfk_l_sky_b", "Delta Sky Club (B)", "lounge", "4"),
    node("jfk_l_airfrance", "Air France Lounge", "lounge", "1"),
    node("jfk_l_primeclass", "Primeclass Lounge", "lounge", "1"),
    node("jfk_l_admirals", "Admirals Club", "lounge", "8"),
], [
    edge("jfk_chk_t4", "jfk_t4_hall", 2), edge("jfk_t4_hall", "jfk_t4_a", 4), edge("jfk_t4_hall", "jfk_t4_b_low", 5),
    edge("jfk_t4_b_low", "jfk_t4_b_high", 7),
    edge("jfk_chk_t1", "jfk_t1_gates", 3), edge("jfk_chk_t8", "jfk_t8_b", 3), edge("jfk_chk_t8", "jfk_t8_c", 4),
    edge("jfk_chk_t5", "jfk_t5_gates", 3),
    edge("jfk_chk_t4", "jfk_chk_t1", 30, "landside", "Exit, take AirTrain to Terminal 1 and clear security again"),
    edge("jfk_chk_t4", "jfk_chk_t8", 30, "landside", "Exit, take AirTrain to Terminal 8 and clear security again"),
    edge("jfk_chk_t4", "jfk_chk_t5", 30, "landside", "Exit, take AirTrain to Terminal 5 and clear security again"),
    edge("jfk_l_centurion", "jfk_t4_hall", 2, note="Turn left after security; the lounge is on level 4"),
    edge("jfk_l_sapphire", "jfk_t4_hall", 2, note="Upper level, just after security"),
    edge("jfk_l_c1", "jfk_t4_hall", 1, note="In the retail hall"),
    edge("jfk_l_hellosky", "jfk_t4_a", 1, note="Next to gate A2"),
    edge("jfk_l_virgin", "jfk_t4_a", 2, note="Above gates A4–A5"),
    edge("jfk_l_sky_a", "jfk_t4_a", 2, note="Near gate A8"),
    edge("jfk_l_sky_b", "jfk_t4_b_low", 2, note="Near gate B31"),
    edge("jfk_l_airfrance", "jfk_t1_gates", 2, note="Level 3 near gate 1"),
    edge("jfk_l_primeclass", "jfk_t1_gates", 2, note="Near gates 8 and 9"),
    edge("jfk_l_admirals", "jfk_t8_c", 2, note="Concourse C, level 3, across from gate 42"),
])
lounge("jfk_centurion", "JFK", "The Centurion Lounge", ["centurion"], "4", "jfk_l_centurion",
       "Terminal 4, level 4, just beyond the TSA checkpoints", daily("05:00", "22:00"), "high", src("amex_network", "up_jfk"))
lounge("jfk_sapphire", "JFK", "Chase Sapphire Lounge by The Club", ["chase_sapphire"], "4", "jfk_l_sapphire",
       "Terminal 4, upper level, just after security", daily("05:00", "23:00"), "medium", src("up_jfk"))
lounge("jfk_capital_one", "JFK", "Capital One Lounge", ["capital_one"], "4", "jfk_l_c1",
       "Terminal 4 retail hall", daily("00:00", "23:59"), "medium", src("up_jfk"))
lounge("jfk_hellosky", "JFK", "HelloSky", ["priority_pass"], "4", "jfk_l_hellosky",
       "Terminal 4, next to gate A2", daily("00:00", "23:59"), "medium", src("up_jfk", "up_pp"),
       conditions={"maxStayMinutes": 180})
lounge("jfk_virgin", "JFK", "Virgin Atlantic Clubhouse", ["priority_pass"], "4", "jfk_l_virgin",
       "Terminal 4, above gates A4–A5", [{"open": "05:00", "close": "08:00"}, {"open": "15:00", "close": "23:30"}],
       "low", src("up_jfk", "up_pp"), conditions={"maxStayMinutes": 180},
       notes="Priority Pass hours are limited and change often.")
lounge("jfk_sky_club_a", "JFK", "Delta Sky Club (Concourse A)", ["delta_sky_club"], "4", "jfk_l_sky_a",
       "Terminal 4, near gate A8", daily("05:00", "22:30"), "medium", src("up_jfk"))
lounge("jfk_sky_club_b", "JFK", "Delta Sky Club (Concourse B)", ["delta_sky_club"], "4", "jfk_l_sky_b",
       "Terminal 4, near gate B31", daily("04:45", "23:30"), "medium", src("up_jfk"))
lounge("jfk_air_france", "JFK", "Air France Lounge", ["priority_pass"], "1", "jfk_l_airfrance",
       "Terminal 1, level 3 near gate 1", daily("07:00", "21:00"), "medium", src("up_pp"), conditions={"maxStayMinutes": 180})
lounge("jfk_primeclass", "JFK", "Primeclass Lounge", ["priority_pass"], "1", "jfk_l_primeclass",
       "Terminal 1, near gates 8 and 9", None, "low", src("up_pp", "up_jfk"),
       conditions={"internationalOnly": True, "maxStayMinutes": 180})
lounge("jfk_admirals_t8", "JFK", "Admirals Club", ["admirals_club"], "8", "jfk_l_admirals",
       "Terminal 8, Concourse C, level 3, across from gate 42", daily("04:15", "22:30"), "medium", src("up_jfk"))

# ---- LGA
airport("LGA", "New York LaGuardia", "America/New_York", [
    node("lga_chk_b", "Terminal B security", "checkpoint", "B"),
    node("lga_b_hall", "Terminal B headhouse (after security)", "hall", "B"),
    node("lga_b_west", "Terminal B gates 1–39 (western concourse)", "gates", "B", gates("", 1, 39)),
    node("lga_b_east", "Terminal B gates 40–59 (eastern concourse)", "gates", "B", gates("", 40, 59)),
    node("lga_chk_c", "Terminal C security", "checkpoint", "C"),
    node("lga_c_gates", "Terminal C gates", "gates", "C", gates("C", 1, 99)),
    node("lga_l_centurion", "Centurion Lounge", "lounge", "B"),
    node("lga_l_sapphire", "Chase Sapphire Lounge", "lounge", "B"),
    node("lga_l_c1", "Capital One Landing", "lounge", "B"),
    node("lga_l_admirals", "Admirals Club", "lounge", "B"),
    node("lga_l_uc", "United Club", "lounge", "B"),
    node("lga_l_sky", "Delta Sky Club", "lounge", "C"),
], [
    edge("lga_chk_b", "lga_b_hall", 2), edge("lga_b_hall", "lga_b_west", 6, note="Cross the bridge to the western concourse"),
    edge("lga_b_hall", "lga_b_east", 6, note="Cross the bridge to the eastern concourse"),
    edge("lga_chk_c", "lga_c_gates", 4),
    edge("lga_chk_b", "lga_chk_c", 30, "landside", "Terminals B and C are not connected airside. Exit, take the terminal bus and clear security again"),
    edge("lga_l_centurion", "lga_b_east", 3, note="Level 4, near the entrance to the eastern concourse bridge"),
    edge("lga_l_sapphire", "lga_b_hall", 3, note="Ground floor"),
    edge("lga_l_c1", "lga_b_west", 2, note="On the bridge to the western gates"),
    edge("lga_l_admirals", "lga_b_west", 2, note="Near gates 30–31"),
    edge("lga_l_uc", "lga_b_east", 2, note="Eastern concourse"),
    edge("lga_l_sky", "lga_c_gates", 2, note="On the Sky Way, to the left as you leave security"),
])
lounge("lga_centurion", "LGA", "The Centurion Lounge", ["centurion"], "B", "lga_l_centurion",
       "Terminal B, level 4, near the entrance to the eastern concourse bridge", [{"days": [1, 2, 3, 4, 5, 6], "open": "05:00", "close": "21:00"}, {"days": [7], "open": "05:00", "close": "20:00"}],
       "medium", src("amex_network", "up_lga"))
lounge("lga_sapphire", "LGA", "Chase Sapphire Lounge by The Club", ["chase_sapphire"], "B", "lga_l_sapphire",
       "Terminal B, ground floor", daily("04:30", "21:30"), "medium", src("up_lga"))
lounge("lga_capital_one", "LGA", "Capital One Landing", ["capital_one"], "B", "lga_l_c1",
       "Terminal B, on the bridge to the western gates", daily("05:00", "22:00"), "medium", src("up_lga"))
lounge("lga_admirals", "LGA", "Admirals Club", ["admirals_club"], "B", "lga_l_admirals",
       "Terminal B western concourse, near gates 30–31", daily("04:30", "21:30"), "medium", src("up_lga"))
lounge("lga_united_club", "LGA", "United Club", ["united_club"], "B", "lga_l_uc",
       "Terminal B eastern concourse (gates 40–59)", daily("05:00", "20:30"), "medium", src("up_lga"))
lounge("lga_sky_club", "LGA", "Delta Sky Club", ["delta_sky_club"], "C", "lga_l_sky",
       "Terminal C, level 4 (entrance on level 3)", [{"days": [1, 2, 3, 4, 5, 6], "open": "05:00", "close": "21:30"}, {"days": [7], "open": "05:00", "close": "19:30"}],
       "medium", src("up_lga"))

# ---- EWR
airport("EWR", "Newark Liberty", "America/New_York", [
    node("ewr_chk_a", "Terminal A security", "checkpoint", "A"),
    node("ewr_a_low", "Gates A1–A19", "gates", "A", gates("A", 1, 19)),
    node("ewr_a_high", "Gates A20–A39", "gates", "A", gates("A", 20, 39)),
    node("ewr_chk_b", "Terminal B security", "checkpoint", "B"),
    node("ewr_b", "Gates B40–B68", "gates", "B", gates("B", 40, 68)),
    node("ewr_chk_c", "Terminal C security", "checkpoint", "C"),
    node("ewr_c1", "Gates C70–C99", "gates", "C", gates("C", 70, 99)),
    node("ewr_c2", "Gates C100–C115", "gates", "C", gates("C", 100, 115)),
    node("ewr_c3", "Gates C120–C139", "gates", "C", gates("C", 120, 139)),
    node("ewr_l_sky", "Delta Sky Club", "lounge", "A"),
    node("ewr_l_uc_a", "United Club (A)", "lounge", "A"),
    node("ewr_l_lh", "Lufthansa Business Lounge", "lounge", "B"),
    node("ewr_l_minute", "Minute Suites", "lounge", "C"),
    node("ewr_l_uc_c1", "United Club (C74)", "lounge", "C"),
    node("ewr_l_uc_c3", "United Club (C123)", "lounge", "C"),
], [
    edge("ewr_chk_a", "ewr_a_low", 3), edge("ewr_a_low", "ewr_a_high", 6), edge("ewr_chk_b", "ewr_b", 4),
    edge("ewr_chk_c", "ewr_c1", 3), edge("ewr_chk_c", "ewr_c2", 5), edge("ewr_chk_c", "ewr_c3", 7),
    edge("ewr_chk_a", "ewr_chk_c", 30, "landside", "Exit, take AirTrain to Terminal C and clear security again"),
    edge("ewr_chk_a", "ewr_chk_b", 30, "landside", "Exit, take AirTrain to Terminal B and clear security again"),
    edge("ewr_chk_b", "ewr_chk_c", 25, "landside", "Exit, take AirTrain and clear security again"),
    edge("ewr_l_sky", "ewr_a_low", 2, note="Near gate A8"),
    edge("ewr_l_uc_a", "ewr_a_high", 2, note="Across from gate A27"),
    edge("ewr_l_lh", "ewr_b", 4, note="Concourse B3, next to gate 60"),
    edge("ewr_l_minute", "ewr_c3", 2, note="Near gate C125"),
    edge("ewr_l_uc_c1", "ewr_c1", 2, note="Near gate C74"),
    edge("ewr_l_uc_c3", "ewr_c3", 2, note="Near gate C123"),
])
lounge("ewr_centurion", "EWR", "The Centurion Lounge", ["centurion"], "A", "ewr_a_low", "Terminal A (opening announced)",
       None, "medium", src("amex_network", "up_ewr"), status="comingSoon")
lounge("ewr_sky_club", "EWR", "Delta Sky Club", ["delta_sky_club"], "A", "ewr_l_sky", "Terminal A, near gate A8",
       [{"days": [1, 2, 3, 4, 5, 6], "open": "05:00", "close": "20:15"}, {"days": [7], "open": "05:00", "close": "18:30"}],
       "medium", src("up_ewr"))
lounge("ewr_united_club_a", "EWR", "United Club (Terminal A)", ["united_club"], "A", "ewr_l_uc_a", "Terminal A, across from gate A27",
       daily("05:00", "22:00"), "medium", src("up_ewr"))
lounge("ewr_lufthansa", "EWR", "Lufthansa Business Lounge", ["priority_pass"], "B", "ewr_l_lh", "Terminal B, Concourse B3, next to gate 60",
       daily("14:15", "21:30"), "low", src("up_ewr"), conditions={"maxStayMinutes": 180},
       notes="One source lists Priority Pass here and another does not; check before going.")
lounge("ewr_minute_suites", "EWR", "Minute Suites", ["priority_pass"], "C", "ewr_l_minute", "Terminal C, near gate C125",
       daily("00:00", "23:59"), "medium", src("up_ewr"), conditions={"maxStayMinutes": 60},
       notes="Private rest suite, one hour with Priority Pass, subject to availability.")
lounge("ewr_united_club_c74", "EWR", "United Club (C74)", ["united_club"], "C", "ewr_l_uc_c1", "Terminal C, near gate C74",
       daily("05:00", "22:00"), "medium", src("up_ewr"))
lounge("ewr_united_club_c123", "EWR", "United Club (C123)", ["united_club"], "C", "ewr_l_uc_c3", "Terminal C, near gate C123",
       daily("05:00", "22:30"), "medium", src("up_ewr"))

# ---- ORD
airport("ORD", "Chicago O'Hare", "America/Chicago", [
    node("ord_chk_t1", "Terminal 1 security", "checkpoint", "1"),
    node("ord_b", "Gates B1–B22", "gates", "1", gates("B", 1, 22)),
    node("ord_c", "Gates C1–C32", "gates", "1", gates("C", 1, 32)),
    node("ord_chk_t2", "Terminal 2 security", "checkpoint", "2"),
    node("ord_e", "Gates E1–E15", "gates", "2", gates("E", 1, 15)),
    node("ord_f", "Gates F1–F14", "gates", "2", gates("F", 1, 14)),
    node("ord_chk_t3", "Terminal 3 security", "checkpoint", "3"),
    node("ord_g", "Gates G1–G21", "gates", "3", gates("G", 1, 21)),
    node("ord_hk", "Gates H1–H18 and K1–K21", "gates", "3", [gates("H", 1, 18), gates("K", 1, 21)]),
    node("ord_l", "Gates L1–L10", "gates", "3", gates("L", 1, 10)),
    node("ord_chk_t5", "Terminal 5 security", "checkpoint", "5"),
    node("ord_m", "Gates M1–M21", "gates", "5", gates("M", 1, 21)),
    node("ord_l_sky", "Delta Sky Club", "lounge", "5"),
    node("ord_l_af", "Air France Lounge", "lounge", "5"),
    node("ord_l_wingtips", "Wingtips Lounge", "lounge", "5"),
    node("ord_l_uc_b6", "United Club (B6)", "lounge", "1"),
    node("ord_l_uc_b18", "United Club (B18)", "lounge", "1"),
    node("ord_l_uc_c10", "United Club (C10)", "lounge", "1"),
    node("ord_l_uc_e7", "United Club (E7)", "lounge", "2"),
    node("ord_l_uc_f9", "United Club (F9)", "lounge", "2"),
    node("ord_l_adm_g8", "Admirals Club (G8)", "lounge", "3"),
    node("ord_l_adm_hk", "Admirals Club (H/K)", "lounge", "3"),
    node("ord_l_adm_l", "Admirals Club (L)", "lounge", "3"),
], [
    edge("ord_chk_t1", "ord_b", 3), edge("ord_chk_t1", "ord_c", 6, note="Take the underground walkway to Concourse C"),
    edge("ord_b", "ord_c", 6, note="Underground walkway between B and C"),
    edge("ord_c", "ord_e", 8, note="Airside walkway from Terminal 1 to Terminal 2"),
    edge("ord_chk_t2", "ord_e", 2), edge("ord_chk_t2", "ord_f", 2), edge("ord_e", "ord_f", 3),
    edge("ord_f", "ord_hk", 6, note="Airside walkway from Terminal 2 to Terminal 3"),
    edge("ord_chk_t3", "ord_hk", 2), edge("ord_hk", "ord_g", 5), edge("ord_hk", "ord_l", 6),
    edge("ord_chk_t5", "ord_m", 3),
    edge("ord_chk_t3", "ord_chk_t5", 30, "landside", "Exit, take the Airport Transit System to Terminal 5 and clear security again"),
    edge("ord_l_sky", "ord_m", 2, note="Concourse M, between gates M11 and M14"),
    edge("ord_l_af", "ord_m", 3, note="Near gate M17"),
    edge("ord_l_wingtips", "ord_m", 3, note="After security, near gate M19"),
    edge("ord_l_uc_b6", "ord_b", 1, note="Near gate B6"), edge("ord_l_uc_b18", "ord_b", 3, note="Near gate B18"),
    edge("ord_l_uc_c10", "ord_c", 2, note="Near gate C10"), edge("ord_l_uc_e7", "ord_e", 2, note="Near gate E7"),
    edge("ord_l_uc_f9", "ord_f", 2, note="Near gate F9"), edge("ord_l_adm_g8", "ord_g", 2, note="Near gate G8"),
    edge("ord_l_adm_hk", "ord_hk", 1, note="H6/K6 crosswalk"), edge("ord_l_adm_l", "ord_l", 1, note="Before gate L1"),
])
lounge("ord_sky_club", "ORD", "Delta Sky Club", ["delta_sky_club"], "5", "ord_l_sky", "Terminal 5, Concourse M, between gates M11 and M14",
       [{"days": [1, 2, 3, 4, 5, 6], "open": "04:30", "close": "20:00"}, {"days": [7], "open": "04:30", "close": "18:30"}], "medium", src("up_ord"))
lounge("ord_air_france", "ORD", "Air France Lounge", ["priority_pass"], "5", "ord_l_af", "Terminal 5, near gate M17",
       daily("05:30", "23:30"), "medium", src("up_ord", "up_pp"), conditions={"maxStayMinutes": 180},
       restrictedWindows=[{"network": "priority_pass", "from": "12:00", "to": "17:00", "note": "No Priority Pass entry"}])
lounge("ord_wingtips", "ORD", "Wingtips Lounge", ["priority_pass"], "5", "ord_l_wingtips", "Terminal 5, Concourse M, after security near gate M19",
       None, "medium", src("up_ord"), conditions={"maxStayMinutes": 180},
       notes="Amex lists Wingtips here; older guides list a Swissport lounge near M13, which it may have replaced.")
for lid, n, nm, loc, h in [("ord_uc_b6", "ord_l_uc_b6", "United Club (B6)", "Terminal 1, near gate B6", ("04:30", "23:00")),
                           ("ord_uc_b18", "ord_l_uc_b18", "United Club (B18)", "Terminal 1, near gate B18", ("05:00", "21:00")),
                           ("ord_uc_c10", "ord_l_uc_c10", "United Club (C10)", "Terminal 1, near gate C10", ("05:00", "21:00")),
                           ("ord_uc_e7", "ord_l_uc_e7", "United Club (E7)", "Terminal 2, near gate E7", ("07:30", "21:00")),
                           ("ord_uc_f9", "ord_l_uc_f9", "United Club (F9)", "Terminal 2, near gate F9", ("05:00", "23:00"))]:
    lounge(lid, "ORD", nm, ["united_club"], loc.split(",")[0].replace("Terminal ", ""), n, loc, daily(*h), "medium", src("up_ord"))
for lid, n, nm, loc, h in [("ord_adm_g8", "ord_l_adm_g8", "Admirals Club (G8)", "Terminal 3, near gate G8", ("06:15", "21:45")),
                           ("ord_adm_hk", "ord_l_adm_hk", "Admirals Club (H/K)", "Terminal 3, H6/K6 crosswalk", ("05:00", "23:00")),
                           ("ord_adm_l", "ord_l_adm_l", "Admirals Club (L)", "Terminal 3, before gate L1", ("05:00", "21:45"))]:
    lounge(lid, "ORD", nm, ["admirals_club"], "3", n, loc, daily(*h), "medium", src("up_ord"))

# ---- DEN
airport("DEN", "Denver International", "America/Denver", [
    node("den_chk_main", "Main terminal security (Great Hall)", "checkpoint", "Main"),
    node("den_chk_abridge", "A Bridge security", "checkpoint", "Main"),
    node("den_train", "Train platform (main terminal)", "train", "Main"),
    node("den_a_center", "Concourse A center (train)", "train", "A"),
    node("den_a_low", "Gates A1–A30", "gates", "A", gates("A", 1, 30)),
    node("den_a_high", "Gates A31–A99", "gates", "A", gates("A", 31, 99)),
    node("den_b_center", "Concourse B center (train)", "train", "B"),
    node("den_b_low", "Gates B1–B39", "gates", "B", gates("B", 1, 39)),
    node("den_b_high", "Gates B40–B99", "gates", "B", gates("B", 40, 99)),
    node("den_c_center", "Concourse C center (train)", "train", "C"),
    node("den_c_low", "Gates C1–C30", "gates", "C", gates("C", 1, 30)),
    node("den_c_high", "Gates C31–C99", "gates", "C", gates("C", 31, 99)),
    node("den_l_centurion", "Centurion Lounge", "lounge", "C"),
    node("den_l_c1", "Capital One Lounge", "lounge", "A"),
    node("den_l_sky", "Delta Sky Club", "lounge", "A"),
    node("den_l_uc_a25", "United Club (A25)", "lounge", "A"),
    node("den_l_uc_b32", "United Club (B32)", "lounge", "B"),
    node("den_l_uc_b44", "United Club (B44)", "lounge", "B"),
    node("den_l_adm", "Admirals Club", "lounge", "C"),
], [
    edge("den_chk_main", "den_train", 3, note="Go down to the train platform"),
    edge("den_chk_abridge", "den_a_center", 6, note="Walk across the A Bridge"),
    edge("den_train", "den_a_center", 4, "train", "Take the train one stop to Concourse A"),
    edge("den_a_center", "den_b_center", 3, "train", "Take the train to Concourse B"),
    edge("den_b_center", "den_c_center", 3, "train", "Take the train to Concourse C"),
    edge("den_a_center", "den_a_low", 4), edge("den_a_center", "den_a_high", 4),
    edge("den_b_center", "den_b_low", 4), edge("den_b_center", "den_b_high", 6),
    edge("den_c_center", "den_c_low", 4), edge("den_c_center", "den_c_high", 4),
    edge("den_l_centurion", "den_c_high", 2, note="Mezzanine near gate C46"),
    edge("den_l_c1", "den_a_high", 2, note="Mezzanine near gate A34"),
    edge("den_l_sky", "den_a_center", 2, note="Level 4"),
    edge("den_l_uc_a25", "den_a_low", 2, note="Near gate A25"),
    edge("den_l_uc_b32", "den_b_low", 2, note="Near gate B32"),
    edge("den_l_uc_b44", "den_b_high", 2, note="Near gate B44"),
    edge("den_l_adm", "den_c_high", 1, note="Mezzanine near gate C32"),
])
lounge("den_centurion", "DEN", "The Centurion Lounge", ["centurion"], "C", "den_l_centurion", "Concourse C, mezzanine near gate C46",
       daily("05:00", "22:00"), "high", src("amex_network", "up_den"))
lounge("den_capital_one", "DEN", "Capital One Lounge", ["capital_one"], "A", "den_l_c1", "Concourse A, mezzanine near gate A34",
       daily("05:00", "21:00"), "medium", src("up_den"))
lounge("den_sky_club", "DEN", "Delta Sky Club", ["delta_sky_club"], "A", "den_l_sky", "Concourse A, level 4",
       [{"days": [1, 2, 3, 4, 5, 6], "open": "04:30", "close": "00:15"}, {"days": [7], "open": "04:30", "close": "19:00"}], "medium", src("up_den"))
lounge("den_uc_a25", "DEN", "United Club (A25)", ["united_club"], "A", "den_l_uc_a25", "Concourse A, near gate A25", daily("05:00", "20:30"), "medium", src("up_den"))
lounge("den_uc_b32", "DEN", "United Club (B32)", ["united_club"], "B", "den_l_uc_b32", "Concourse B, near gate B32", daily("05:30", "21:00"), "medium", src("up_den"))
lounge("den_uc_b44", "DEN", "United Club (B44)", ["united_club"], "B", "den_l_uc_b44", "Concourse B, near gate B44", daily("05:30", "21:00"), "medium", src("up_den"))
lounge("den_admirals", "DEN", "Admirals Club", ["admirals_club"], "C", "den_l_adm", "Concourse C, mezzanine near gate C32", daily("04:30", "23:30"), "medium", src("up_den"))

# ---- SLC
airport("SLC", "Salt Lake City International", "America/Denver", [
    node("slc_chk", "Security checkpoint", "checkpoint", "Main"),
    node("slc_a_center", "Concourse A center", "hall", "A"),
    node("slc_a_low", "Gates A1–A20", "gates", "A", gates("A", 1, 20)),
    node("slc_a_high", "Gates A21–A99", "gates", "A", gates("A", 21, 99)),
    node("slc_b_center", "Concourse B (tunnel end), gates B1–B20", "gates", "B", gates("B", 1, 20)),
    node("slc_b_far", "Gates B21–B99", "gates", "B", gates("B", 21, 99)),
    node("slc_l_centurion", "Centurion Lounge", "lounge", "B"),
    node("slc_l_sky_a", "Delta Sky Club (A)", "lounge", "A"),
    node("slc_l_sky_b", "Delta Sky Club (B)", "lounge", "B"),
    node("slc_l_minute", "Minute Suites", "lounge", "A"),
], [
    edge("slc_chk", "slc_a_center", 3), edge("slc_a_center", "slc_a_low", 4), edge("slc_a_center", "slc_a_high", 5),
    edge("slc_chk", "slc_b_center", 12, note="Take the River Tunnel to Concourse B (airport says 7–21 min end to end)"),
    edge("slc_a_center", "slc_b_center", 12, note="River Tunnel between Concourses A and B"),
    edge("slc_b_center", "slc_b_far", 6),
    edge("slc_l_centurion", "slc_b_far", 2, note="Level 3, near gate B31"),
    edge("slc_l_sky_a", "slc_a_center", 2, note="Level 2, east of Airport Plaza"),
    edge("slc_l_sky_b", "slc_b_center", 3, note="Center of Concourse B"),
    edge("slc_l_minute", "slc_a_high", 3, note="Near gate A33"),
])
lounge("slc_centurion", "SLC", "The Centurion Lounge", ["centurion"], "B", "slc_l_centurion", "Concourse B, level 3, near gate B31",
       daily("04:45", "23:15"), "medium", src("amex_network", "up_slc"))
lounge("slc_sky_club_a", "SLC", "Delta Sky Club (Concourse A)", ["delta_sky_club"], "A", "slc_l_sky_a", "Concourse A, level 2, east of Airport Plaza",
       daily("04:45", "23:15"), "medium", src("up_slc"))
lounge("slc_sky_club_b", "SLC", "Delta Sky Club (Concourse B)", ["delta_sky_club"], "B", "slc_l_sky_b", "Center of Concourse B",
       daily("05:45", "22:30"), "medium", src("up_slc"))
lounge("slc_minute_suites", "SLC", "Minute Suites", ["priority_pass"], "A", "slc_l_minute", "Concourse A, near gate A33",
       daily("00:00", "23:59"), "medium", src("up_slc"), conditions={"maxStayMinutes": 60},
       notes="Private rest suite, one hour with Priority Pass, subject to availability.")

# ---- LAX
airport("LAX", "Los Angeles International", "America/Los_Angeles", [
    node("lax_chk_t2", "Terminal 2 security", "checkpoint", "2"), node("lax_t2", "Terminal 2 gates 21–29", "gates", "2", gates("", 21, 29)),
    node("lax_chk_t3", "Terminal 3 security", "checkpoint", "3"), node("lax_t3", "Terminal 3 gates 30–39", "gates", "3", gates("", 30, 39)),
    node("lax_chk_tbit", "Tom Bradley (TBIT) security", "checkpoint", "B"),
    node("lax_tbit_hall", "Tom Bradley great hall", "hall", "B"),
    node("lax_tbit_gates", "Tom Bradley gates 130–159", "gates", "B", gates("", 130, 159)),
    node("lax_tbit_west", "West Gates 201–225", "gates", "B", gates("", 201, 225)),
    node("lax_chk_t4", "Terminal 4 security", "checkpoint", "4"), node("lax_t4", "Terminal 4 gates 40–49", "gates", "4", gates("", 40, 49)),
    node("lax_chk_t5", "Terminal 5 security", "checkpoint", "5"), node("lax_t5", "Terminal 5 gates 50–59", "gates", "5", gates("", 50, 59)),
    node("lax_chk_t6", "Terminal 6 security", "checkpoint", "6"), node("lax_t6", "Terminal 6 gates 60–69", "gates", "6", gates("", 60, 69)),
    node("lax_chk_t7", "Terminal 7 security", "checkpoint", "7"), node("lax_t7", "Terminal 7 gates 70–79", "gates", "7", gates("", 70, 79)),
    node("lax_chk_t8", "Terminal 8 security", "checkpoint", "8"), node("lax_t8", "Terminal 8 gates 80–89", "gates", "8", gates("", 80, 89)),
    node("lax_l_centurion", "Centurion Lounge", "lounge", "B"),
    node("lax_l_sky", "Delta Sky Club", "lounge", "3"),
    node("lax_l_adm_t4", "Admirals Club (T4)", "lounge", "4"),
    node("lax_l_adm_tbit", "Admirals Club (TBIT)", "lounge", "B"),
    node("lax_l_uc", "United Club", "lounge", "7"),
], [
    edge("lax_chk_t2", "lax_t2", 2), edge("lax_chk_t3", "lax_t3", 2), edge("lax_chk_tbit", "lax_tbit_hall", 2),
    edge("lax_chk_t4", "lax_t4", 2), edge("lax_chk_t5", "lax_t5", 2), edge("lax_chk_t6", "lax_t6", 2),
    edge("lax_chk_t7", "lax_t7", 2), edge("lax_chk_t8", "lax_t8", 2),
    edge("lax_t2", "lax_t3", 4, note="Airside connector between Terminals 2 and 3"),
    edge("lax_t3", "lax_tbit_hall", 8, note="Airside connector from Terminal 3 to Tom Bradley"),
    edge("lax_tbit_hall", "lax_tbit_gates", 5), edge("lax_tbit_gates", "lax_tbit_west", 10, note="Walkway to the West Gates"),
    edge("lax_tbit_hall", "lax_t4", 6, note="Airside connector from Tom Bradley to Terminal 4"),
    edge("lax_t4", "lax_t5", 5), edge("lax_t5", "lax_t6", 5), edge("lax_t6", "lax_t7", 5), edge("lax_t7", "lax_t8", 4),
    edge("lax_l_centurion", "lax_tbit_hall", 2, note="Take the elevator on the left from level 4 down to level 2"),
    edge("lax_l_sky", "lax_t3", 2, note="Level 3 near gate 34"),
    edge("lax_l_adm_t4", "lax_t4", 2, note="Near gate 41"),
    edge("lax_l_adm_tbit", "lax_tbit_gates", 2, note="Level 4, between gates 151 and 153"),
    edge("lax_l_uc", "lax_t7", 2),
])
lounge("lax_centurion", "LAX", "The Centurion Lounge", ["centurion"], "B", "lax_l_centurion", "Tom Bradley International Terminal: after security walk toward the bridge to the Great Hall, then take the elevator on the left from level 4 to level 2",
       daily("06:00", "22:00"), "medium", src("amex_network", "up_lax"))
lounge("lax_sky_club", "LAX", "Delta Sky Club", ["delta_sky_club"], "3", "lax_l_sky", "Terminal 3, level 3, near gate 34",
       daily("04:15", "00:30"), "medium", src("up_lax"))
lounge("lax_admirals_t4", "LAX", "Admirals Club (Terminal 4)", ["admirals_club"], "4", "lax_l_adm_t4", "Terminal 4, near gate 41",
       daily("04:30", "01:00"), "medium", src("up_lax"))
lounge("lax_admirals_tbit", "LAX", "Admirals Club (Tom Bradley)", ["admirals_club"], "B", "lax_l_adm_tbit", "Tom Bradley, level 4, between gates 151 and 153",
       daily("04:30", "00:15"), "medium", src("up_lax"))
lounge("lax_united_club", "LAX", "United Club", ["united_club"], "7", "lax_l_uc", "Terminal 7", None, "low", src("up_lax"))

# ---------------------------------------------------------------- write
def write(name, obj):
    with open(os.path.join(OUT, name), "w") as f:
        json.dump(obj, f, indent=1, ensure_ascii=False)
        f.write("\n")

for l in LOUNGES:
    if l["id"] in AMENITIES: l["amenities"] = AMENITIES[l["id"]]
    for k in EXTRA_SOURCES.get(l["id"], []): l["sources"].append(S[k])
assert set(AMENITIES) <= {l["id"] for l in LOUNGES}, set(AMENITIES) - {l["id"] for l in LOUNGES}

os.makedirs(OUT, exist_ok=True)
write("carriers.json", [{"code": c, "name": n, **({"alliance": a} if a else {})} for c, n, a in CARRIERS])
write("programs.json", P)
write("rules.json", R)
write("airports.json", AIRPORTS)
write("lounges.json", LOUNGES)
write("manifest.json", {"dataVersion": VERIFIED, "schema": 1})

# sanity checks
ids = {n["id"] for a in AIRPORTS for n in a["nodes"]}
for a in AIRPORTS:
    for e in a["edges"]:
        assert e["from"] in ids and e["to"] in ids, e
for l in LOUNGES:
    assert l["node"] in ids, l["id"]
pids = {p["id"] for p in P}
for r in R:
    for g in r["grantedBy"]:
        assert g in pids, (r["id"], g)
for p in P:
    for i in p.get("includes", []):
        assert i in pids, (p["id"], i)
print(f"{len(AIRPORTS)} airports, {len(LOUNGES)} lounges, {len(R)} rules, {len(P)} programs")
