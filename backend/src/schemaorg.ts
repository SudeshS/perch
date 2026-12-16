import type { Cabin, ParsedFlight } from "./types";
import { toUTC } from "./time";

/**
 * Reads schema.org FlightReservation markup that many airlines embed in confirmation emails
 * (JSON-LD <script type="application/ld+json">). See https://developers.google.com/workspace/gmail/markup/reference/flight-reservation
 */
type Json = Record<string, unknown>;

function asArray<T>(v: T | T[] | undefined | null): T[] {
  if (v === undefined || v === null) return [];
  return Array.isArray(v) ? v : [v];
}

function str(v: unknown): string | undefined {
  if (typeof v === "string") return v.trim() || undefined;
  if (typeof v === "number") return String(v);
  return undefined;
}

function typeOf(o: Json): string[] {
  return asArray(o["@type"] as string | string[]).map((t) => String(t).replace(/^.*[/#]/, ""));
}

/** Pulls every JSON-LD object out of an HTML document, flattening arrays and @graph. */
export function jsonLdObjects(html: string): Json[] {
  const out: Json[] = [];
  const re = /<script[^>]*type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi;
  let m: RegExpExecArray | null;
  while ((m = re.exec(html))) {
    const raw = m[1].replace(/<!--|-->/g, "").trim();
    try {
      walk(JSON.parse(raw), out);
    } catch {
      // Malformed markup: ignore this block and try the others.
    }
  }
  return out;
}

function walk(v: unknown, out: Json[]) {
  if (Array.isArray(v)) return v.forEach((x) => walk(x, out));
  if (v && typeof v === "object") {
    const o = v as Json;
    if (o["@graph"]) walk(o["@graph"], out);
    if (o["@type"]) out.push(o);
  }
}

function cabinFrom(text?: string): Cabin | undefined {
  if (!text) return undefined;
  const t = text.toLowerCase();
  if (t.includes("basic")) return "basicEconomy";
  if (t.includes("premium") && (t.includes("economy") || t.includes("select") || t.includes("plus"))) return "premiumEconomy";
  if (t.includes("first")) return "first";
  if (t.includes("business") || t.includes("polaris") || t.includes("delta one") || t.includes("mint")) return "business";
  if (t.includes("economy") || t.includes("main") || t.includes("coach")) return "economy";
  return undefined;
}

function airportCode(v: unknown): string | undefined {
  if (typeof v === "string") return /^[A-Z]{3}$/i.test(v) ? v.toUpperCase() : undefined;
  const o = v as Json | undefined;
  return str(o?.iataCode)?.toUpperCase();
}

function airlineCode(v: unknown): string | undefined {
  const o = v as Json | undefined;
  return str(o?.iataCode)?.toUpperCase() ?? (typeof v === "string" && /^[A-Z0-9]{2}$/i.test(v) ? v.toUpperCase() : undefined);
}

export function flightsFromSchemaOrg(html: string): ParsedFlight[] {
  const flights: ParsedFlight[] = [];
  for (const o of jsonLdObjects(html)) {
    if (!typeOf(o).includes("FlightReservation")) continue;
    if (str(o.reservationStatus)?.toLowerCase().includes("cancelled")) continue;
    const f = (asArray(o.reservationFor as Json | Json[])[0] ?? {}) as Json;
    const origin = airportCode(f.departureAirport);
    const destination = airportCode(f.arrivalAirport);
    const carrier = airlineCode(f.airline) ?? airlineCode(f.provider);
    let number = str(f.flightNumber);
    const depRaw = str(f.departureTime);
    if (!origin || !destination || !carrier || !number || !depRaw) continue;
    number = number.replace(/^[A-Z]{2}\s*/i, "");
    const departure = toUTC(depRaw, origin);
    if (!departure) continue;
    const ticket = asArray(o.reservedTicket as Json | Json[])[0];
    const seat = (ticket?.ticketedSeat ?? {}) as Json;
    const passengers = asArray(o.underName as Json | Json[]).map((p) => str(p?.name)).filter((x): x is string => !!x);
    const arrRaw = str(f.arrivalTime);
    flights.push({
      confirmationCode: str(o.reservationNumber),
      passengers,
      marketingCarrier: carrier,
      operatingCarrier: airlineCode(f.operatedBy) ?? undefined,
      flightNumber: number,
      origin,
      destination,
      departure,
      arrival: arrRaw ? toUTC(arrRaw, destination) : undefined,
      departureTerminal: str(f.departureTerminal),
      departureGate: str(f.departureGate),
      arrivalTerminal: str(f.arrivalTerminal),
      arrivalGate: str(f.arrivalGate),
      cabin: cabinFrom(str(o.airplaneSeatClass) ?? str((o.airplaneSeatClass as Json)?.name) ?? str(seat.seatingType)),
    });
  }
  return dedupe(flights);
}

/** Same leg listed once per passenger: merge passenger lists. */
export function dedupe(flights: ParsedFlight[]): ParsedFlight[] {
  const byKey = new Map<string, ParsedFlight>();
  for (const f of flights) {
    const k = `${f.marketingCarrier}${f.flightNumber}|${f.departure}`;
    const prev = byKey.get(k);
    if (prev) prev.passengers = [...new Set([...prev.passengers, ...f.passengers])];
    else byKey.set(k, { ...f, passengers: [...f.passengers] });
  }
  return [...byKey.values()];
}
