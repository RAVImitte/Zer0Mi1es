import { type Claim, compose, type Message } from "./message.ts";
import type { Sent } from "./fcm.ts";

export interface Post {
  send(token: string, message: Message): Promise<Sent>;
  dropDevices(tokens: string[]): Promise<void>;
}

export interface Parts extends Post {
  /** The signed-in person this access token belongs to, or null. */
  whoIs(token: string): Promise<string | null>;
  claim(sender: string, table: string, type: string | null, reply: string | null): Promise<Claim | null>;
}

const TABLES = new Set([
  "love_drops",
  "voice_drops",
  "connection_signals",
  "daily_answers",
  "daily_photos",
  "promises",
  "photo_reactions",
  // Older apps still ask. Nothing is sent.
  "daily_outfits",
]);

const answer = (status: number, body: Record<string, unknown>) => Response.json(body, { status });
const word = (value: unknown) => typeof value === "string" && value.length <= 40 ? value : null;

/**
 * To every phone of the receiver. Returns how many it reached.
 *
 * Logs hold no names, words or device tokens.
 */
export async function deliver(claim: Claim, post: Post): Promise<number> {
  const message = compose(claim);
  if (!message) return 0;
  const results = await Promise.all(claim.tokens.map((device) => post.send(device, message)));
  const gone = claim.tokens.filter((_, i) => results[i] === "gone");
  if (gone.length > 0) await post.dropDevices(gone);
  const reached = results.filter((result) => result === "ok").length;
  console.log(`${claim.kind}: ${reached} of ${results.length} devices, ${message.channel}`);
  return reached;
}

/**
 * The app says only which kind of thing it just saved. Who did it comes from
 * their sign-in, and what they did from the database, so nobody can send a
 * notification in someone else's name or with words of their own.
 */
export async function handle(request: Request, parts: Parts): Promise<Response> {
  if (request.method !== "POST") return answer(405, { error: "Use POST" });
  const token = /^Bearer (.+)$/i.exec(request.headers.get("Authorization") ?? "")?.[1];
  const sender = token ? await parts.whoIs(token) : null;
  if (!sender) return answer(401, { error: "Sign in first" });

  // Older apps send more than this. The rest is ignored on purpose.
  const body = await request.json().catch(() => null);
  const table = word(body?.table);
  if (!table || !TABLES.has(table)) return answer(400, { error: "Unknown kind" });
  const record = typeof body.record === "object" && body.record !== null ? body.record : {};

  try {
    const claim = await parts.claim(sender, table, word(record.type), word(record.status));
    return answer(200, { sent: claim !== null && await deliver(claim, parts) > 0 });
  } catch (e) {
    console.error(`${table} failed:`, e instanceof Error ? e.message : "unknown");
    return answer(500, { error: "Not sent" });
  }
}
