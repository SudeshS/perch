# OpenStreetMap gates and lounges

`gates_lounges.csv` holds airport gate and lounge positions for SFO, ORD, EWR, JFK, LGA, SLC, DEN and LAX.
`tools/build_data.py` folds them into `airports.json` as `features`, and the app uses them to put
gate areas, lounges and the exact departure gate on the map.

Data © OpenStreetMap contributors, available under the Open Database License (ODbL) 1.0:
https://www.openstreetmap.org/copyright

- Source: Overpass API (overpass-api.de), queried December 16, 2026, for `aeroway=gate` and
  lounge-like features (`amenity=lounge`, `aeroway=lounge`, names containing Lounge / Club / Centurion)
  inside each airport.
- Cleanup: non-lounges dropped by hand (bars, a road, signs, lounge lobbies); level = first integer of
  the `level` tag; duplicate airport+kind+name rows removed; names kept as tagged (including OSM typos).
- OSM had no security checkpoints mapped at these airports in Dec 2026. Checkpoints are placed at
  runtime from Mapbox's indoor map, which is shown live and never stored (Mapbox terms).
