/**
 * Time zones for airports Perch is likely to see. Airline markup usually carries a UTC offset;
 * this table is only used when a time arrives without one.
 */
export const AIRPORT_TZ: Record<string, string> = {
  SFO: "America/Los_Angeles", LAX: "America/Los_Angeles", SAN: "America/Los_Angeles", SEA: "America/Los_Angeles",
  PDX: "America/Los_Angeles", SJC: "America/Los_Angeles", OAK: "America/Los_Angeles", LAS: "America/Los_Angeles",
  SMF: "America/Los_Angeles", BUR: "America/Los_Angeles", SNA: "America/Los_Angeles",
  PHX: "America/Phoenix",
  DEN: "America/Denver", SLC: "America/Denver", BOI: "America/Boise", ABQ: "America/Denver",
  ORD: "America/Chicago", MDW: "America/Chicago", DFW: "America/Chicago", IAH: "America/Chicago", AUS: "America/Chicago",
  MSP: "America/Chicago", MSY: "America/Chicago", STL: "America/Chicago", MCI: "America/Chicago", HOU: "America/Chicago",
  BNA: "America/Chicago",
  JFK: "America/New_York", LGA: "America/New_York", EWR: "America/New_York", BOS: "America/New_York",
  ATL: "America/New_York", DCA: "America/New_York", IAD: "America/New_York", MIA: "America/New_York",
  FLL: "America/New_York", MCO: "America/New_York", CLT: "America/New_York", PHL: "America/New_York",
  DTW: "America/Detroit", TPA: "America/New_York", RDU: "America/New_York", BWI: "America/New_York",
  HNL: "Pacific/Honolulu", ANC: "America/Anchorage",
  YVR: "America/Vancouver", YYZ: "America/Toronto", MEX: "America/Mexico_City", CUN: "America/Cancun",
  LHR: "Europe/London", CDG: "Europe/Paris", AMS: "Europe/Amsterdam", FRA: "Europe/Berlin", MUC: "Europe/Berlin",
  ZRH: "Europe/Zurich", DUB: "Europe/Dublin", MAD: "Europe/Madrid", FCO: "Europe/Rome", IST: "Europe/Istanbul",
  NRT: "Asia/Tokyo", HND: "Asia/Tokyo", ICN: "Asia/Seoul", HKG: "Asia/Hong_Kong", SIN: "Asia/Singapore",
  TPE: "Asia/Taipei", DEL: "Asia/Kolkata", BOM: "Asia/Kolkata", DXB: "Asia/Dubai", DOH: "Asia/Qatar",
  SYD: "Australia/Sydney",
};

const HAS_OFFSET = /(Z|[+-]\d{2}:?\d{2})$/i;

/** Offset in minutes of `tz` from UTC at the given instant. */
function offsetMinutes(tz: string, at: Date): number {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: tz, hourCycle: "h23", year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", minute: "2-digit", second: "2-digit",
  }).formatToParts(at);
  const get = (t: string) => Number(parts.find((p) => p.type === t)?.value);
  const asUTC = Date.UTC(get("year"), get("month") - 1, get("day"), get("hour"), get("minute"), get("second"));
  return Math.round((asUTC - at.getTime()) / 60000);
}

/**
 * Converts a time to a UTC ISO string. Accepts ISO strings with an offset, or local wall-clock
 * times ("2027-03-10T18:00") which are interpreted in the airport's zone, or with a fallback offset.
 */
export function toUTC(value: string, airport?: string, fallbackOffset?: string): string | undefined {
  const v = value.trim();
  if (!v) return undefined;
  if (HAS_OFFSET.test(v)) {
    const d = new Date(v);
    return isNaN(d.getTime()) ? undefined : d.toISOString();
  }
  const m = v.match(/^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2}))?/);
  if (!m) return undefined;
  const [y, mo, d, h, mi, s] = [m[1], m[2], m[3], m[4], m[5], m[6] ?? "0"].map(Number);
  const naive = Date.UTC(y, mo - 1, d, h, mi, s);
  const tz = airport ? AIRPORT_TZ[airport.toUpperCase()] : undefined;
  if (tz) {
    // Two passes handle the DST boundary correctly in all but the skipped hour.
    let guess = naive - offsetMinutes(tz, new Date(naive)) * 60000;
    guess = naive - offsetMinutes(tz, new Date(guess)) * 60000;
    return new Date(guess).toISOString();
  }
  if (fallbackOffset && /^[+-]\d{2}:?\d{2}$/.test(fallbackOffset)) {
    const sign = fallbackOffset.startsWith("-") ? -1 : 1;
    const digits = fallbackOffset.replace(/[+\-:]/g, "");
    const mins = Number(digits.slice(0, 2)) * 60 + Number(digits.slice(2, 4));
    return new Date(naive - sign * mins * 60000).toISOString();
  }
  return undefined;
}
