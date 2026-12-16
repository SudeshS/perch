# Perch

An iOS app that shows every airport lounge you can get into for your flight, how long it takes to walk there, and how long you can stay before walking to your gate.

Status: early personal build (v0.1). Not on the App Store.

## What's here

| Folder | What it is |
|---|---|
| `LoungeKit/` | Swift package with the core logic: lounge data, access rules, walking graph and the time planner. Has unit tests. |
| `ios/` | The SwiftUI app (iOS 17+). |
| `backend/` | Cloudflare Worker that receives forwarded airline emails, keeps only flights where you are a passenger, and serves them to the app. |
| `tools/build_data.py` | Generates LoungeKit's JSON data (airports, lounges, rules, programs). Edit this, then run it. |

## Run the app

1. On a Mac with Xcode 16 or later: `cd ios && ./setup.sh` (installs XcodeGen with Homebrew if needed and opens the project).
2. In Xcode, pick your team under Signing & Capabilities, then run on a simulator or your iPhone.
3. Pick your programs on first launch (for example, The Platinum Card), then add a flight with the + button.

## Run the tests

- Core logic: `cd LoungeKit && swift test`
- Backend: `cd backend && npm install && npm test`

## How the time math works

For each lounge you're eligible for:

- leave lounge by = boarding time − walk from lounge to gate − buffer
- usable minutes = leave lounge by − the later of (now + walk to lounge, the program's entry window, opening time)

Opening hours, Priority Pass blackout windows and maximum stays cap the result. Centurion lounges are pinned first when they give at least 20 minutes (configurable). Connections use the connection window (Centurion: 5 hours) and start from the arrival gate.

## Data and its limits

- **Lounges and rules** for SFO, JFK, LGA, EWR, ORD, DEN, SLC and LAX come from Amex's Centurion pages and travel sites (mostly Upgraded Points), checked December 2026. Each lounge and rule lists its sources, a confidence level and the date checked, and the app shows them.
- **Walking times are hand estimates** from public terminal maps, marked low confidence, until they're timed on real trips.
- Rules change often. The backend serves a data pack (`/v1/data`) so updates don't need an App Store release.

## Email import (optional)

Flights can arrive automatically from Gmail:

1. Deploy the backend: create a D1 database (`npx wrangler d1 create perch`), put its id in `backend/wrangler.toml`, apply `schema.sql`, set `IMPORT_DOMAIN`, then `npm run deploy`.
2. In Cloudflare Email Routing for that domain, add a catch-all rule that sends mail to the `perch-import` Worker.
3. In the app: Settings → Set up Gmail forwarding. Enter your name as on tickets and the Worker URL, and create your import address.
4. In Gmail, add that address as a forwarding address (the app shows Gmail's confirmation link), then add the filter the app shows.
5. After registering, set `ALLOW_REGISTRATION = "false"` and redeploy.

The backend reads schema.org flight markup first. If `ANTHROPIC_API_KEY` is set as a Worker secret, emails without markup are sent to Claude to extract the flights. Bookings where you're not a passenger are counted and dropped; raw emails are never stored.

## Renaming the app

The name "Perch" appears in `ios/project.yml` (name, bundle id, display name), `backend/wrangler.toml` (`name`) and this README. LoungeKit has no app name in it.

## Not affiliated

Perch is not affiliated with American Express, Priority Pass, or any airline or lounge operator. Program names are used only to describe access rules.
