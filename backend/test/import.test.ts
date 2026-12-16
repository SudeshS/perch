import { describe, expect, it } from "vitest";
import { isSamePerson, userIsPassenger } from "../src/passenger";
import { flightsFromSchemaOrg } from "../src/schemaorg";
import { forwardingConfirmation, importEmail, looksLikeItinerary, type ParsedEmail } from "../src/email";
import { toUTC } from "../src/time";

// All names and bookings below are made up.
const LEGAL = "JORDAN A RIVERA";

const reservation = (name: string, extra: Record<string, unknown> = {}) => ({
  "@context": "http://schema.org",
  "@type": "FlightReservation",
  reservationNumber: "ABC123",
  reservationStatus: "http://schema.org/Confirmed",
  underName: { "@type": "Person", name },
  airplaneSeatClass: "Main Cabin",
  reservationFor: {
    "@type": "Flight",
    flightNumber: "1234",
    airline: { "@type": "Airline", name: "Delta", iataCode: "DL" },
    departureAirport: { "@type": "Airport", iataCode: "LGA" },
    arrivalAirport: { "@type": "Airport", iataCode: "SFO" },
    departureTime: "2027-03-10T18:00:00-05:00",
    arrivalTime: "2027-03-10T21:35:00-08:00",
    departureTerminal: "C",
    ...extra,
  },
});

const html = (objs: unknown) => `<html><head><script type="application/ld+json">${JSON.stringify(objs)}</script></head><body>Trip</body></html>`;

describe("passenger matching", () => {
  it("matches common airline name formats", () => {
    expect(isSamePerson(LEGAL, "Jordan Rivera")).toBe(true);
    expect(isSamePerson(LEGAL, "RIVERA/JORDAN")).toBe(true);
    expect(isSamePerson(LEGAL, "RIVERA/JORDANA MR")).toBe(true); // first + middle initial run together
    expect(isSamePerson(LEGAL, "Mr. Jordan A. Rivera")).toBe(true);
  });
  it("rejects family members and other people", () => {
    expect(isSamePerson(LEGAL, "Maria Rivera")).toBe(false);
    expect(isSamePerson(LEGAL, "Jordan Smith")).toBe(false);
    expect(userIsPassenger(LEGAL, [])).toBe(false);
  });
});

describe("schema.org parsing", () => {
  it("reads a FlightReservation and converts times to UTC", () => {
    const [f] = flightsFromSchemaOrg(html(reservation("RIVERA/JORDAN")));
    expect(f.marketingCarrier).toBe("DL");
    expect(f.flightNumber).toBe("1234");
    expect(f.origin).toBe("LGA");
    expect(f.departure).toBe("2027-03-10T23:00:00.000Z");
    expect(f.cabin).toBe("economy");
    expect(f.departureTerminal).toBe("C");
  });
  it("merges one reservation per passenger into one leg", () => {
    const flights = flightsFromSchemaOrg(html([reservation("Jordan Rivera"), reservation("Maria Rivera")]));
    expect(flights).toHaveLength(1);
    expect(flights[0].passengers).toHaveLength(2);
  });
  it("uses the airport time zone when the time has no offset", () => {
    const [f] = flightsFromSchemaOrg(html(reservation("Jordan Rivera", { departureTime: "2027-07-10T08:00:00" })));
    expect(f.departure).toBe("2027-07-10T12:00:00.000Z"); // LGA is UTC-4 in July
  });
  it("skips cancelled reservations and handles @graph", () => {
    const cancelled = { ...reservation("Jordan Rivera"), reservationStatus: "http://schema.org/Cancelled" };
    expect(flightsFromSchemaOrg(html(cancelled))).toHaveLength(0);
    expect(flightsFromSchemaOrg(html({ "@graph": [reservation("Jordan Rivera")] }))).toHaveLength(1);
  });
});

describe("importEmail", () => {
  const email = (h: string, subject = "Your trip confirmation"): ParsedEmail => ({ from: "noreply@delta.com", subject, html: h, text: "" });

  it("keeps the user's flights and drops someone else's booking", async () => {
    const mine = await importEmail(email(html(reservation("Jordan Rivera"))), LEGAL);
    expect(mine.kept).toHaveLength(1);
    const theirs = await importEmail(email(html(reservation("Maria Rivera"))), LEGAL);
    expect(theirs.kept).toHaveLength(0);
    expect(theirs.skippedNotPassenger).toBe(1);
  });

  it("only calls the LLM fallback for itinerary-looking mail without markup", async () => {
    let calls = 0;
    const llm = async () => { calls++; return []; };
    await importEmail({ from: "x@united.com", subject: "Save 20% on your next trip", html: "", text: "Deals!" }, LEGAL, llm);
    expect(calls).toBe(0);
    const itinerary = { from: "x@united.com", subject: "Your flight confirmation", html: "", text: "Confirmation number ABC123. Flight UA 1 departs SFO." };
    expect(looksLikeItinerary(itinerary)).toBe(true);
    await importEmail(itinerary, LEGAL, llm);
    expect(calls).toBe(1);
  });
});

describe("Gmail forwarding confirmation", () => {
  it("extracts the link and code", () => {
    const c = forwardingConfirmation({
      from: "forwarding-noreply@google.com",
      subject: "(#123456789) Gmail Forwarding Confirmation - Receive Mail from someone@gmail.com",
      html: "",
      text: "To allow forwarding, click https://mail-settings.google.com/mail/vf-abc123-XYZ and confirm. Confirmation code: 123456789",
    });
    expect(c?.code).toBe("123456789");
    expect(c?.url).toBe("https://mail-settings.google.com/mail/vf-abc123-XYZ");
  });
  it("ignores other mail", () => {
    expect(forwardingConfirmation({ from: "a@delta.com", subject: "Trip", html: "", text: "" })).toBeNull();
  });
});

describe("time conversion", () => {
  it("handles offsets, zones and fallbacks", () => {
    expect(toUTC("2027-01-15T09:30", "SFO")).toBe("2027-01-15T17:30:00.000Z");
    expect(toUTC("2027-01-15T09:30", "XXX", "+09:00")).toBe("2027-01-15T00:30:00.000Z");
    expect(toUTC("2027-01-15T09:30", "XXX")).toBeUndefined();
  });
});
