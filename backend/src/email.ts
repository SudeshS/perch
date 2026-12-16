import PostalMime from "postal-mime";
import type { ParsedFlight } from "./types";
import { flightsFromSchemaOrg } from "./schemaorg";
import { userIsPassenger } from "./passenger";

export interface ParsedEmail {
  from: string;
  subject: string;
  html: string;
  text: string;
}

export async function parseRaw(raw: ArrayBuffer | Uint8Array | string): Promise<ParsedEmail> {
  const email = await PostalMime.parse(raw);
  return {
    from: (email.from?.address ?? "").toLowerCase(),
    subject: email.subject ?? "",
    html: email.html ?? "",
    text: email.text ?? htmlToText(email.html ?? ""),
  };
}

export function htmlToText(html: string): string {
  return html
    .replace(/<(script|style)[\s\S]*?<\/\1>/gi, " ")
    .replace(/<br\s*\/?>|<\/(p|div|tr|li|h\d)>/gi, "\n")
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;/g, " ")
    .replace(/&amp;/g, "&")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&quot;/g, '"')
    .replace(/[ \t]+/g, " ")
    .replace(/\n\s*\n+/g, "\n")
    .trim();
}

/** Gmail's "confirm forwarding" email, sent to the import address when the user adds it. */
export interface ForwardingConfirmation {
  url?: string;
  code?: string;
}

export function forwardingConfirmation(email: ParsedEmail): ForwardingConfirmation | null {
  const isGmail = email.from.endsWith("@google.com") && /forwarding confirmation/i.test(email.subject);
  if (!isGmail) return null;
  const body = `${email.text}\n${email.html}`;
  const url = body.match(/https:\/\/mail(?:-settings)?\.google\.com\/mail\/[^\s"'<>]+/)?.[0];
  const code = (email.subject.match(/#(\d{6,})/) ?? body.match(/confirmation code:?\s*(\d{6,})/i))?.[1];
  return { url: url?.replace(/&amp;/g, "&"), code };
}

export interface ImportOutcome {
  kept: ParsedFlight[];
  /** Flights found where the user is not a passenger. They are counted, never stored. */
  skippedNotPassenger: number;
  method: "schema.org" | "llm" | "none";
}

/**
 * Turns one forwarded email into the user's flights.
 * `llm` is injected so tests can run without network access.
 */
export async function importEmail(
  email: ParsedEmail,
  legalName: string,
  llm?: (subject: string, text: string) => Promise<ParsedFlight[]>,
): Promise<ImportOutcome> {
  let flights = email.html ? flightsFromSchemaOrg(email.html) : [];
  let method: ImportOutcome["method"] = flights.length ? "schema.org" : "none";
  if (!flights.length && llm && looksLikeItinerary(email)) {
    flights = await llm(email.subject, email.text || htmlToText(email.html));
    method = flights.length ? "llm" : "none";
  }
  const kept = flights.filter((f) => userIsPassenger(legalName, f.passengers));
  return { kept, skippedNotPassenger: flights.length - kept.length, method };
}

/** Cheap pre-check so newsletters and receipts don't cost an API call. */
export function looksLikeItinerary(email: ParsedEmail): boolean {
  const hay = `${email.subject}\n${email.text.slice(0, 20000)}`.toLowerCase();
  const hasCode = /confirmation (number|code|#)|record locator|booking reference|trip details|itinerary|check in/.test(hay);
  const hasFlight = /\b(flight|depart|departs|departure)\b/.test(hay);
  return hasCode && hasFlight;
}
