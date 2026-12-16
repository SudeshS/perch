/**
 * Decides whether a booking is the user's own. Airline emails write names many ways:
 * "JORDAN A RIVERA", "RIVERA/JORDANA", "Rivera/Jordan Alex Mr", "Mr. Jordan Rivera".
 * A match needs the user's last name plus their first name (or a run-together first+middle).
 */
const TITLES = new Set(["MR", "MRS", "MS", "MISS", "MSTR", "DR", "PROF", "MX"]);

export function nameTokens(name: string): string[] {
  return name
    .normalize("NFKD")
    .replace(/[̀-ͯ]/g, "")
    .toUpperCase()
    .replace(/[^A-Z/ ]/g, " ")
    .replace(/\//g, " ")
    .split(/\s+/)
    .filter((t) => t.length > 0 && !TITLES.has(t));
}

export function isSamePerson(legalName: string, passenger: string): boolean {
  const user = nameTokens(legalName);
  const pax = nameTokens(passenger);
  if (user.length === 0 || pax.length === 0) return false;
  const first = user[0];
  const last = user[user.length - 1];
  if (user.length === 1) return pax.includes(first);
  if (!pax.includes(last)) return false;
  // Remove one copy of the last name, then look for the first name.
  const rest = [...pax];
  rest.splice(rest.indexOf(last), 1);
  return rest.some((t) => t === first || (t.startsWith(first) && t.length > first.length) ||
    // airline truncation, e.g. "SUDES" for long names
    (first.length >= 5 && t.length >= 4 && first.startsWith(t)));
}

/** True when the user is among the passengers. An empty passenger list is treated as not matching. */
export function userIsPassenger(legalName: string, passengers: string[]): boolean {
  return passengers.some((p) => isSamePerson(legalName, p));
}
