import { assert, assertEquals } from "@std/assert";
import type { Claim, Message } from "../push-notification/message.ts";
import { type Parts, remind } from "./handler.ts";

const due = (kind: string, token: string): Claim => ({
  kind,
  name: "Mira Rao",
  quiet: false,
  tokens: [token],
  facts: { mood: "Sad" },
});

function fakes(more: Partial<Parts> = {}) {
  const sent: [string, Message][] = [], dropped: string[][] = [];
  const parts: Parts = {
    claim: (secret) => Promise.resolve(secret === "right" ? [due("visit", "a"), due("mood", "b")] : null),
    send: (token, message) => {
      sent.push([token, message]);
      return Promise.resolve(token === "b" ? "gone" : "ok");
    },
    dropDevices: (tokens) => {
      dropped.push(tokens);
      return Promise.resolve();
    },
    ...more,
  };
  return { parts, sent, dropped };
}
const call = (secret?: string, method = "POST") =>
  new Request("http://x", { method, headers: secret ? { "x-reminders-secret": secret } : {} });

Deno.test("only the schedule may call", async () => {
  for (const secret of [undefined, "wrong", "x".repeat(300)]) {
    const f = fakes();
    const response = await remind(call(secret), f.parts);
    assertEquals([response.status, f.sent.length], [401, 0]);
    assertEquals(await response.json(), { error: "Not for you" });
  }
  assertEquals((await remind(call("right", "GET"), fakes().parts)).status, 405);
});

Deno.test("everything due goes out, and dead phones are dropped", async () => {
  const f = fakes();
  assertEquals(await (await remind(call("right"), f.parts)).json(), { due: 2, sent: 1 });
  assertEquals(f.sent.map(([token, m]) => [token, m.title]), [
    ["a", "🧳 You meet Mira tomorrow"],
    ["b", "💙 Mira feels sad"],
  ]);
  assertEquals(f.dropped, [["b"]]);
});

Deno.test("one that fails does not stop the next", async () => {
  const f = fakes({
    send: (token) => token === "a" ? Promise.reject(new Error("no")) : Promise.resolve("ok"),
  });
  assertEquals(await (await remind(call("right"), f.parts)).json(), { due: 2, sent: 1 });
  const broken = fakes({ claim: () => Promise.reject(new Error("claim_reminders 42883")) });
  assertEquals((await remind(call("right"), broken.parts)).status, 500);
});

Deno.test("logs hold no names, moods or device tokens", async () => {
  const lines: string[] = [];
  const { log, error } = console;
  console.log = console.error = (...all: unknown[]) => lines.push(all.join(" "));
  try {
    await remind(call("right"), fakes({ claim: () => Promise.resolve([due("mood", "device-token")]) }).parts);
  } finally {
    Object.assign(console, { log, error });
  }
  assertEquals(lines.length, 1);
  assert(!/Mira|Sad|sad|device-token|right/.test(lines[0]), lines[0]);
});
