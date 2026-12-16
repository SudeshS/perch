import Anthropic from "@anthropic-ai/sdk";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import { z } from "zod";
import type { ParsedFlight } from "./types";
import { toUTC } from "./time";

/**
 * Fallback for airline emails without schema.org markup: asks Claude to pull out the flights.
 * Only used when ANTHROPIC_API_KEY is set. The email text is sent to the Anthropic API.
 */
const FlightSchema = z.object({
  marketingCarrier: z.string().describe("2-character IATA airline code, e.g. UA"),
  operatingCarrier: z.string().nullable().describe("IATA code of the operating airline if different, else null"),
  flightNumber: z.string().describe("Digits only, e.g. 1234"),
  origin: z.string().describe("3-letter IATA departure airport"),
  destination: z.string().describe("3-letter IATA arrival airport"),
  departureLocal: z.string().describe("Local departure time at the origin airport, YYYY-MM-DDTHH:MM"),
  departureUtcOffset: z.string().nullable().describe("Origin UTC offset like -08:00 if stated or certain, else null"),
  arrivalLocal: z.string().nullable().describe("Local arrival time at the destination, YYYY-MM-DDTHH:MM, or null"),
  departureTerminal: z.string().nullable(),
  departureGate: z.string().nullable(),
  arrivalTerminal: z.string().nullable(),
  arrivalGate: z.string().nullable(),
  cabin: z.enum(["basicEconomy", "economy", "premiumEconomy", "business", "first"]).nullable(),
});

const ExtractionSchema = z.object({
  isFlightItinerary: z
    .boolean()
    .describe("True only for a booking confirmation, itinerary, check-in or flight change email with concrete flights"),
  confirmationCode: z.string().nullable(),
  passengers: z.array(z.string()).describe("Every passenger name exactly as written"),
  flights: z.array(FlightSchema),
});

const SYSTEM = `You extract flight itineraries from airline emails for a travel app.
Return only flights that are booked and not cancelled. Ignore marketing, award balance, refund,
receipt-only and survey emails (set isFlightItinerary to false and return no flights).
Copy passenger names exactly as they appear. Use null for anything the email does not state.
Do not guess gates or terminals.`;

export async function flightsFromLLM(apiKey: string, subject: string, text: string): Promise<ParsedFlight[]> {
  const client = new Anthropic({ apiKey });
  const response = await client.beta.messages.parse({
    model: "claude-opus-5-5",
    max_tokens: 16000,
    betas: ["server-side-fallback-2026-07-01"],
    fallbacks: "default",
    output_config: { effort: "low", format: betaZodOutputFormat(ExtractionSchema) },
    system: SYSTEM,
    messages: [{ role: "user", content: `Subject: ${subject}\n\n${text}` }],
  });
  if (response.stop_reason === "refusal" || response.stop_reason === "max_tokens") return [];
  const out = response.parsed_output;
  if (!out || !out.isFlightItinerary) return [];
  const flights: ParsedFlight[] = [];
  for (const f of out.flights) {
    const origin = f.origin.toUpperCase();
    const destination = f.destination.toUpperCase();
    const departure = toUTC(f.departureLocal, origin, f.departureUtcOffset ?? undefined);
    if (!departure || !/^[A-Z0-9]{2}$/.test(f.marketingCarrier.toUpperCase())) continue;
    flights.push({
      confirmationCode: out.confirmationCode ?? undefined,
      passengers: out.passengers,
      marketingCarrier: f.marketingCarrier.toUpperCase(),
      operatingCarrier: f.operatingCarrier?.toUpperCase() || undefined,
      flightNumber: f.flightNumber.replace(/\D/g, ""),
      origin,
      destination,
      departure,
      arrival: f.arrivalLocal ? toUTC(f.arrivalLocal, destination) : undefined,
      departureTerminal: f.departureTerminal ?? undefined,
      departureGate: f.departureGate ?? undefined,
      arrivalTerminal: f.arrivalTerminal ?? undefined,
      arrivalGate: f.arrivalGate ?? undefined,
      cabin: f.cabin ?? undefined,
    });
  }
  return flights;
}
