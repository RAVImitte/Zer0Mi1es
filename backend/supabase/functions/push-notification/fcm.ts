import { importPKCS8, SignJWT } from "jose";
import type { Message } from "./message.ts";

export type Sent = "ok" | "gone" | "failed";

interface Account {
  project_id: string;
  client_email: string;
  private_key: string;
}

/** The body Google wants for one device. */
export function envelope(token: string, message: Message, now = new Date()) {
  const quiet = message.channel === "quiet";
  return {
    message: {
      token,
      notification: { title: message.title, body: message.body },
      data: { open: message.open, tag: message.tag },
      android: {
        priority: quiet ? "NORMAL" : "HIGH",
        ttl: `${message.ttl}s`,
        notification: { channel_id: message.channel, tag: message.tag },
      },
      apns: {
        headers: {
          "apns-priority": quiet ? "5" : "10",
          "apns-expiration": String(Math.floor(now.getTime() / 1000) + message.ttl),
          "apns-collapse-id": message.tag,
        },
        payload: {
          aps: {
            "thread-id": message.channel,
            "interruption-level": quiet ? "passive" : "active",
            ...(quiet ? {} : { sound: "default" }),
          },
        },
      },
    },
  };
}

export class Firebase {
  #access: { token: string; until: number } | null = null;

  constructor(
    private readonly account: Account,
    private readonly go: typeof fetch = fetch,
    private readonly wait = (ms: number) => new Promise((done) => setTimeout(done, ms)),
  ) {}

  async send(token: string, message: Message): Promise<Sent> {
    const body = JSON.stringify(envelope(token, message));
    for (let attempt = 0; attempt < 2; attempt++) {
      if (attempt > 0) await this.wait(500);
      try {
        const response = await this.go(
          `https://fcm.googleapis.com/v1/projects/${this.account.project_id}/messages:send`,
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              Authorization: `Bearer ${await this.#token()}`,
            },
            body,
          },
        );
        if (response.ok) {
          await response.body?.cancel();
          return "ok";
        }
        const code = errorCode(await response.json().catch(() => null));
        if (code === "UNREGISTERED") return "gone";
        console.error(`Google said ${response.status} ${code}`);
        if (response.status === 401) this.#access = null;
        else if (response.status !== 429 && response.status < 500) return "failed";
      } catch (e) {
        console.error("Google not reached:", e instanceof Error ? e.message : "unknown");
      }
    }
    return "failed";
  }

  /** Lasts an hour, so one is enough for many notifications. */
  async #token(): Promise<string> {
    const now = Date.now();
    if (this.#access && this.#access.until > now) return this.#access.token;
    const key = await importPKCS8(this.account.private_key.replace(/\\n/g, "\n"), "RS256");
    const assertion = await new SignJWT({
      scope: "https://www.googleapis.com/auth/firebase.messaging",
    })
      .setProtectedHeader({ alg: "RS256", typ: "JWT" })
      .setIssuer(this.account.client_email)
      .setAudience("https://oauth2.googleapis.com/token")
      .setIssuedAt()
      .setExpirationTime("1h")
      .sign(key);
    const response = await this.go("https://oauth2.googleapis.com/token", {
      method: "POST",
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion,
      }),
    });
    const granted = await response.json();
    if (!response.ok || !granted.access_token) {
      throw new Error(`sign-in refused with ${response.status}`);
    }
    this.#access = {
      token: granted.access_token,
      until: now + (Number(granted.expires_in) - 300) * 1000,
    };
    return this.#access.token;
  }
}

function errorCode(body: unknown): string {
  // deno-lint-ignore no-explicit-any
  const error = (body as any)?.error;
  // deno-lint-ignore no-explicit-any
  const detail = error?.details?.find((d: any) => d.errorCode)?.errorCode;
  return String(detail ?? error?.status ?? "unknown");
}
