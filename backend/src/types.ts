export type Cabin = "basicEconomy" | "economy" | "premiumEconomy" | "business" | "first";

/** One flight leg as the app stores it. Times are ISO 8601 in UTC. */
export interface ParsedFlight {
  confirmationCode?: string;
  passengers: string[];
  marketingCarrier: string;
  operatingCarrier?: string;
  flightNumber: string;
  origin: string;
  destination: string;
  departure: string;
  arrival?: string;
  departureTerminal?: string;
  departureGate?: string;
  arrivalTerminal?: string;
  arrivalGate?: string;
  cabin?: Cabin;
}

export interface ExtractResult {
  flights: ParsedFlight[];
  method: "schema.org" | "llm" | "none";
}
