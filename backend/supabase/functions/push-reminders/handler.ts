import { deliver, type Post } from "../push-notification/handler.ts";
import type { Claim } from "../push-notification/message.ts";

export interface Parts extends Post {
  /** Everything due right now, marked as announced. Null for a wrong secret. */
  claim(secret: string): Promise<Claim[] | null>;
}

const answer = (status: number, body: Record<string, unknown>) => Response.json(body, { status });

/**
 * Called by the database every ten minutes when something is due. Nobody is
 * signed in then, so it proves itself with a secret that only it knows.
 */
export async function remind(request: Request, parts: Parts): Promise<Response> {
  if (request.method !== "POST") return answer(405, { error: "Use POST" });
  const secret = request.headers.get("x-reminders-secret");
  if (!secret || secret.length > 200) return answer(401, { error: "Not for you" });
  try {
    const claims = await parts.claim(secret);
    if (!claims) return answer(401, { error: "Not for you" });
    let reached = 0;
    for (const claim of claims) {
      // One that fails must not stop the next couple's.
      try {
        if (await deliver(claim, parts) > 0) reached++;
      } catch (e) {
        console.error(`${claim.kind} failed:`, e instanceof Error ? e.message : "unknown");
      }
    }
    return answer(200, { due: claims.length, sent: reached });
  } catch (e) {
    console.error("reminders failed:", e instanceof Error ? e.message : "unknown");
    return answer(500, { error: "Not sent" });
  }
}
