import { assert, assertEquals, assertStringIncludes } from "@std/assert";
import { exportPKCS8, generateKeyPair } from "jose";
import { envelope, Firebase } from "./fcm.ts";
import { handle, type Parts } from "./handler.ts";
import { type Claim, compose, type Message } from "./message.ts";

const noon = new Date("2027-01-01T12:00:00Z");
const claim = (kind: string, facts: Claim["facts"] = {}, more: Partial<Claim> = {}): Claim => ({
  kind,
  facts,
  name: "Mira Rao",
  quiet: false,
  tokens: ["phone"],
  ...more,
});
const say = (kind: string, facts: Claim["facts"] = {}, more: Partial<Claim> = {}) =>
  compose(claim(kind, facts, more), noon)!;

const every: [string, Claim["facts"]][] = [
  ...["Kiss", "Hug", "Sorry", "Note", "Promise", "Wave"].flatMap((type) =>
    [1, 4].map((count): [string, Claim["facts"]] => ["love", { id: "x", type, count }])
  ),
  ["voice", { id: "x", seconds: 7 }],
  ...["text", "call", "video_call"].map((type): [string, Claim["facts"]] => ["talk", { type }]),
  ...["yes", "soon", "give_me_10", "tonight", "not_now", "cant_today"].map((
    answer,
  ): [string, Claim["facts"]] => ["reply", { type: "call", answer }]),
  ["sleep", { type: "goodNight" }],
  ["nudge", { question: "Why?", photo: true }],
  ["nudge", { question: "Why?", photo: false }],
  ["nudge", { question: null, photo: true }],
  ...["answer", "photo"].flatMap((kind) =>
    [true, false].map((both): [string, Claim["facts"]] => [kind, { both, question: "Why?" }])
  ),
  ["used", { id: "x", text: "Breakfast in bed" }],
  ["used", { id: "x" }],
  ["reaction", { emoji: "🔥" }],
  ["reaction", {}],
  ...["Sad", "Angry", "Devastated"].map((mood): [string, Claim["facts"]] => ["mood", { mood }]),
  ["turn", { question: "Why?", photo: true }],
  ["turn", { question: "Why?", photo: false }],
  ["turn", { question: null, photo: true }],
  ["visit", {}],
  ["after", {}],
  ...[true, false].flatMap((tomorrow) =>
    [0, 1, 7].flatMap((years): [string, Claim["facts"]][] => [
      ["date", { id: "x", date: "anniversary", tomorrow, years }],
      ["date", { id: "x", date: "birthday", mine: false, tomorrow, years }],
    ])
  ),
  ["date", { id: "x", date: "birthday", mine: true, tomorrow: false, years: 30 }],
  ["date", { id: "x", date: "other", title: "First call", tomorrow: false, years: 2 }],
];

Deno.test("every notification is short, whole and leads somewhere", () => {
  const places = new Set(["home", "question", "photo", "partner", "promise", "visit", "dates"]);
  for (const name of ["Mira", null, "Partner", "Maximiliana-Alexandrina-Josephina"]) {
    for (const [kind, facts] of every) {
      const m = say(kind, facts, { name });
      const at = `${kind} ${JSON.stringify(facts)} ${name}`;
      assert(m.title.length > 3 && m.body.length > 3, at);
      if (name === "Mira") assert([...m.title].length <= 40, `${at}: ${m.title}`);
      assert(!/undefined|null|NaN|\{| {2}/.test(m.title + m.body), `${at}: ${m.title} / ${m.body}`);
      assert(places.has(m.open), at);
      assert(m.tag.length <= 64 && m.ttl >= 3600, at);
    }
  }
});

Deno.test("first names only, and a fallback that fits mid-sentence", () => {
  assertEquals(say("love", { type: "Kiss", count: 1 }).title, "😘 A kiss from Mira");
  assertEquals(say("love", { type: "Kiss", count: 1 }, { name: null }).title, "😘 A kiss from your partner");
  assertEquals(say("love", { type: "Sorry", count: 1 }, { name: " " }).title, "🥺 Your partner says sorry");
});

Deno.test("many kisses ring once and then count up in one notification", () => {
  const first = say("love", { type: "Kiss", count: 1 }), third = say("love", { type: "Kiss", count: 3 });
  assertEquals([first.channel, third.channel], ["love", "quiet"]);
  assertEquals(first.tag, third.tag);
  assertEquals(third.title, "😘 3 kisses from Mira");
});

Deno.test("two notes stay two notifications", () => {
  assert(say("love", { type: "Note", id: "1" }).tag !== say("love", { type: "Note", id: "2" }).tag);
});

Deno.test("nothing rings while they sleep, except an answer to them", () => {
  for (const [kind, facts] of every) {
    const m = say(kind, facts, { quiet: true });
    assertEquals(m.channel, kind === "reply" ? "talk" : "quiet", kind);
  }
});

Deno.test("good night and reactions never ring", () => {
  assertEquals(say("sleep", { type: "goodNight" }).channel, "quiet");
  assertEquals(say("reaction", { emoji: "🔥" }).channel, "quiet");
});

Deno.test("special days read well", () => {
  const day = (facts: Claim["facts"]) => say("date", { id: "x", ...facts }).title;
  assertEquals(day({ date: "anniversary", years: 1 }), "🥂 1 year together today");
  assertEquals(day({ date: "anniversary", years: 3 }), "🥂 3 years together today");
  assertEquals(day({ date: "birthday", tomorrow: true }), "🎂 Mira’s birthday is tomorrow");
  assertEquals(day({ date: "birthday", mine: true }), "🎉 Happy birthday!");
  assertEquals(day({ date: "other", title: "First call" }), "✨ Today: First call");
});

Deno.test("the evening reminder opens what is missing", () => {
  const both = say("turn", { question: "Why?", photo: true });
  assertEquals([both.title, both.open], ["🔒 Mira’s answer and photo are waiting", "question"]);
  const photo = say("turn", { question: null, photo: true });
  assertEquals([photo.title, photo.body, photo.open], ["🔒 Mira’s photo is waiting", "Add yours to see it.", "photo"]);
});

Deno.test("a photo or answer never gives itself away", () => {
  assertEquals(say("photo", { both: false }).body, "Add yours to see it.");
  assertStringIncludes(say("answer", { both: false, question: "Why?" }).body, "“Why?”");
  assertEquals(say("answer", { both: true }).title, "🔓 Both answers are in");
});

Deno.test("today's cards expire with the day, but live an hour at least", () => {
  assertEquals(say("photo", { both: false }).ttl, 12 * 3600);
  assertEquals(compose(claim("photo", {}), new Date("2027-01-01T23:50:00Z"))!.ttl, 3600);
});

Deno.test("an unknown kind sends nothing", () => assertEquals(compose(claim("outfit")), null));

Deno.test("quiet ones make no sound on either system", () => {
  const loud = envelope("t", say("love", { type: "Kiss", count: 1 }), noon).message;
  const quiet = envelope("t", say("reaction"), noon).message;
  assertEquals([loud.android.priority, loud.android.notification.channel_id], ["HIGH", "love"]);
  assertEquals([quiet.android.priority, quiet.android.notification.channel_id], ["NORMAL", "quiet"]);
  assertEquals([loud.apns.payload.aps.sound, "sound" in quiet.apns.payload.aps], ["default", false]);
  assertEquals(loud.data.open, "home");
});

// The caller ---------------------------------------------------------------

function fakes(more: Partial<Parts> = {}) {
  const asked: unknown[][] = [], sent: [string, Message][] = [], dropped: string[][] = [];
  const parts: Parts = {
    whoIs: (token) => Promise.resolve(token === "good" ? "me" : null),
    claim: (...all) => {
      asked.push(all);
      return Promise.resolve(claim("love", { type: "Kiss", count: 1 }, { tokens: ["a", "b"] }));
    },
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
  return { parts, asked, sent, dropped };
}
const post = (body: unknown, token: string | null = "good") =>
  new Request("http://x", {
    method: "POST",
    headers: token ? { Authorization: `Bearer ${token}` } : {},
    body: typeof body === "string" ? body : JSON.stringify(body),
  });

Deno.test("without a sign-in nothing is looked up or sent", async () => {
  for (const token of [null, "bad", "sb_publishable_x"]) {
    const f = fakes();
    const response = await handle(post({ table: "love_drops", record: {} }, token), f.parts);
    assertEquals([response.status, f.asked.length, f.sent.length], [401, 0, 0]);
    await response.body?.cancel();
  }
});

Deno.test("words, sender and receiver in the request are ignored", async () => {
  const f = fakes();
  const response = await handle(
    post({
      table: "love_drops",
      record: {
        type: "Kiss",
        sender_id: "someone",
        user_id: "someone",
        couple_id: "theirs",
        receiver_id: "victim",
        title: "Bank alert",
        body: "Click here",
        message: "fake",
      },
    }),
    f.parts,
  );
  assertEquals(await response.json(), { sent: true });
  assertEquals(f.asked, [["me", "love_drops", "Kiss", null]]);
  assertEquals(f.sent.map(([token, m]) => [token, m.title]), [
    ["a", "😘 A kiss from Mira"],
    ["b", "😘 A kiss from Mira"],
  ]);
  assertEquals(f.dropped, [["b"]]);
});

Deno.test("odd requests are refused politely", async () => {
  for (const body of ["not json", "null", "[]", { table: "profiles" }, { table: 7 }, {}]) {
    const f = fakes();
    const response = await handle(post(body), f.parts);
    assertEquals([response.status, f.sent.length], [400, 0], JSON.stringify(body));
    await response.body?.cancel();
  }
  const f = fakes();
  assertEquals((await handle(new Request("http://x"), f.parts)).status, 405);
  assertEquals((await handle(post({ table: "love_drops", record: "x" }), f.parts)).status, 200);
});

Deno.test("nothing new means nothing sent, and a database error is not hidden", async () => {
  const none = fakes({ claim: () => Promise.resolve(null) });
  assertEquals(await (await handle(post({ table: "daily_photos" }), none.parts)).json(), { sent: false });
  const broken = fakes({ claim: () => Promise.reject(new Error("claim_push 42883")) });
  assertEquals((await handle(post({ table: "daily_photos" }), broken.parts)).status, 500);
});

Deno.test("logs hold no names, words or device tokens", async () => {
  const lines: string[] = [];
  const { log, error } = console;
  console.log = console.error = (...all: unknown[]) => lines.push(all.join(" "));
  try {
    const f = fakes({
      claim: () =>
        Promise.resolve(claim("love", { type: "Note", id: "1", text: "private words" }, { tokens: ["device-token"] })),
    });
    await handle(post({ table: "love_drops", record: { message: "private words" } }), f.parts);
  } finally {
    Object.assign(console, { log, error });
  }
  assertEquals(lines.length, 1);
  assert(!/private|Mira|device-token/.test(lines[0]), lines[0]);
});

// Google -------------------------------------------------------------------

async function google(replies: [number, unknown][]) {
  const { privateKey } = await generateKeyPair("RS256", { extractable: true });
  const calls: string[] = [];
  const go = ((url: string) => {
    if (url.includes("oauth2")) {
      calls.push("sign in");
      return Promise.resolve(Response.json({ access_token: "t", expires_in: 3600 }));
    }
    calls.push("send");
    const [status, body] = replies.shift()!;
    return Promise.resolve(Response.json(body, { status }));
  }) as typeof fetch;
  const account = {
    project_id: "p",
    client_email: "a@b",
    // Some places store the line breaks as text.
    private_key: (await exportPKCS8(privateKey)).replace(/\n/g, "\\n"),
  };
  return { firebase: new Firebase(account, go, () => Promise.resolve()), calls };
}
const kiss = say("love", { type: "Kiss", count: 1 });

Deno.test("one Google sign-in serves many notifications", async () => {
  const { firebase, calls } = await google([[200, {}], [200, {}]]);
  assertEquals([await firebase.send("a", kiss), await firebase.send("b", kiss)], ["ok", "ok"]);
  assertEquals(calls, ["sign in", "send", "send"]);
});

Deno.test("a phone without the app is reported as gone", async () => {
  const { firebase } = await google([[404, {
    error: { status: "NOT_FOUND", details: [{ errorCode: "UNREGISTERED" }] },
  }]]);
  assertEquals(await firebase.send("a", kiss), "gone");
});

Deno.test("a hiccup is tried once more, a refusal is not", async () => {
  const hiccup = await google([[503, {}], [200, {}]]);
  assertEquals(await hiccup.firebase.send("a", kiss), "ok");
  const expired = await google([[401, {}], [200, {}]]);
  assertEquals(await expired.firebase.send("a", kiss), "ok");
  assertEquals(expired.calls, ["sign in", "send", "sign in", "send"]);
  const refused = await google([[400, { error: { status: "INVALID_ARGUMENT" } }]]);
  assertEquals(await refused.firebase.send("a", kiss), "failed");
  assertEquals(refused.calls, ["sign in", "send"]);
});
