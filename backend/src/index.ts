import { forwardingConfirmation, importEmail, parseRaw } from "./email";
import { flightsFromLLM } from "./llm";
import type { ParsedFlight } from "./types";
import datapack from "./datapack.json";

export interface Env {
  DB: D1Database;
  /** Domain that receives mail via Cloudflare Email Routing, e.g. import.example.com */
  IMPORT_DOMAIN: string;
  /** "true" to let new users register. Turn off once you have your account. */
  ALLOW_REGISTRATION?: string;
  /** Optional: enables the Claude fallback for emails without schema.org markup. */
  ANTHROPIC_API_KEY?: string;
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

async function sha256(s: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function randomId(bytes: number, alphabet = "abcdefghijkmnpqrstuvwxyz23456789"): string {
  const buf = crypto.getRandomValues(new Uint8Array(bytes));
  return [...buf].map((b) => alphabet[b % alphabet.length]).join("");
}

interface UserRow {
  id: string;
  alias: string;
  legal_name: string;
  fwd_url: string | null;
  fwd_code: string | null;
  last_email_at: string | null;
  skipped_not_passenger: number;
}

async function authUser(req: Request, env: Env): Promise<UserRow | null> {
  const token = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return null;
  return env.DB.prepare("SELECT * FROM users WHERE token_hash = ?").bind(await sha256(token)).first<UserRow>();
}

export default {
  async fetch(req: Request, env: Env): Promise<Response> {
    const url = new URL(req.url);
    try {
      if (req.method === "POST" && url.pathname === "/v1/register") {
        if (env.ALLOW_REGISTRATION !== "true") return json({ error: "Registration is closed" }, 403);
        const body = (await req.json().catch(() => ({}))) as { legalName?: string };
        const legalName = (body.legalName ?? "").trim();
        if (legalName.length < 3) return json({ error: "legalName is required" }, 400);
        const token = randomId(32, "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789");
        const alias = `u-${randomId(10)}`;
        await env.DB.prepare(
          "INSERT INTO users (id, alias, token_hash, legal_name, created_at) VALUES (?, ?, ?, ?, ?)",
        ).bind(crypto.randomUUID(), alias, await sha256(token), legalName, new Date().toISOString()).run();
        return json({ token, importAddress: `${alias}@${env.IMPORT_DOMAIN}` });
      }

      if (req.method === "GET" && url.pathname === "/v1/data") {
        if (url.searchParams.get("since") === datapack.dataVersion) return new Response(null, { status: 304 });
        return json(datapack);
      }

      const user = await authUser(req, env);
      if (!user) return json({ error: "Unauthorized" }, 401);

      if (req.method === "GET" && url.pathname === "/v1/flights") {
        const since = new Date(Date.now() - 2 * 86400_000).toISOString();
        const rows = await env.DB.prepare(
          "SELECT id, data FROM flights WHERE user_id = ? AND departure >= ? ORDER BY departure",
        ).bind(user.id, since).all<{ id: string; data: string }>();
        return json(rows.results.map((r) => {
          const { passengers: _omit, ...rest } = JSON.parse(r.data) as ParsedFlight;
          return { id: r.id, ...rest };
        }));
      }

      if (req.method === "GET" && url.pathname === "/v1/status") {
        return json({
          forwardingConfirmationURL: user.fwd_url,
          forwardingConfirmationCode: user.fwd_code,
          lastEmailAt: user.last_email_at,
          skippedNotPassenger: user.skipped_not_passenger,
        });
      }

      if (req.method === "DELETE" && url.pathname === "/v1/account") {
        await env.DB.batch([
          env.DB.prepare("DELETE FROM flights WHERE user_id = ?").bind(user.id),
          env.DB.prepare("DELETE FROM users WHERE id = ?").bind(user.id),
        ]);
        return json({ deleted: true });
      }

      return json({ error: "Not found" }, 404);
    } catch (e) {
      console.error("request failed", (e as Error).message);
      return json({ error: "Server error" }, 500);
    }
  },

  /** Cloudflare Email Routing hands every message for the import domain to this handler. */
  async email(message: ForwardableEmailMessage, env: Env): Promise<void> {
    const alias = message.to.split("@")[0].toLowerCase();
    const user = await env.DB.prepare("SELECT * FROM users WHERE alias = ?").bind(alias).first<UserRow>();
    if (!user) {
      message.setReject("Unknown address");
      return;
    }
    const raw = await new Response(message.raw).arrayBuffer();
    const email = await parseRaw(raw);
    const now = new Date().toISOString();

    const fwd = forwardingConfirmation(email);
    if (fwd) {
      await env.DB.prepare("UPDATE users SET fwd_url = ?, fwd_code = ?, last_email_at = ? WHERE id = ?")
        .bind(fwd.url ?? null, fwd.code ?? null, now, user.id).run();
      return;
    }

    const llm = env.ANTHROPIC_API_KEY
      ? (subject: string, text: string) => flightsFromLLM(env.ANTHROPIC_API_KEY!, subject, text)
      : undefined;
    const outcome = await importEmail(email, user.legal_name, llm);

    const stmts = outcome.kept.map((f) =>
      env.DB.prepare(
        `INSERT INTO flights (id, user_id, dedupe_key, departure, data, created_at) VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT(user_id, dedupe_key) DO UPDATE SET data = excluded.data, departure = excluded.departure`,
      ).bind(crypto.randomUUID(), user.id, `${f.marketingCarrier}${f.flightNumber}|${f.departure.slice(0, 10)}`,
        f.departure, JSON.stringify(f), now),
    );
    stmts.push(
      env.DB.prepare("UPDATE users SET last_email_at = ?, skipped_not_passenger = skipped_not_passenger + ? WHERE id = ?")
        .bind(now, outcome.skippedNotPassenger, user.id),
    );
    await env.DB.batch(stmts);
    // The raw email is not stored anywhere; only parsed flights for the user are kept.
    console.log(`import ${outcome.method}: kept ${outcome.kept.length}, skipped ${outcome.skippedNotPassenger}`);
  },
};
