/** What the database says really happened. See claim_push and due_reminders in migration 36. */
export interface Claim {
  kind: string;
  name: string | null;
  /** The receiver is asleep, or outside the hours they set. */
  quiet: boolean;
  tokens: string[];
  // deno-lint-ignore no-explicit-any
  facts: Record<string, any>;
}

/** The app makes these channels, in lib/features/notifications/notice.dart. */
export type Channel = "love" | "messages" | "talk" | "daily" | "days" | "quiet";

export interface Message {
  title: string;
  body: string;
  /** Where a tap leads, as placeToOpen in the app knows it. Older apps open Home. */
  open: string;
  channel: Channel;
  /** A newer one with the same tag takes the place of the older one. */
  tag: string;
  /** Seconds after which it is too late to deliver. */
  ttl: number;
}

const HOUR = 3600;
const DAY = 24 * HOUR;

/** Like firstName in the app. */
function firstName(name: string | null): string | null {
  const trimmed = name?.trim() ?? "";
  if (trimmed === "" || trimmed === "Partner") return null;
  return [...trimmed.split(/\s+/)[0]].slice(0, 24).join("");
}

/** The shared day ends at midnight UTC, and today's cards with it. */
function untilDayEnds(now: Date): number {
  const next = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1);
  return Math.max(HOUR, Math.floor((next - now.getTime()) / 1000));
}

function clean(text: unknown): string {
  return typeof text === "string" ? text.trim().replace(/\s+/g, " ") : "";
}

export function compose(claim: Claim, now = new Date()): Message | null {
  const { facts } = claim;
  const known = firstName(claim.name);
  const Name = known ?? "Your partner";
  const name = known ?? "your partner";
  const today = untilDayEnds(now);

  const message = ((): Message | null => {
    switch (claim.kind) {
      case "love":
        return love(facts, Name, name);
      case "voice":
        return {
          title: `🎙️ ${Name} sent a voice note`,
          body: `${facts.seconds} ${facts.seconds === 1 ? "second" : "seconds"}. Tap to listen.`,
          open: "home",
          channel: "messages",
          tag: `voice:${facts.id}`,
          ttl: DAY,
        };
      case "talk":
        return {
          title: {
            call: `📞 ${Name} wants to call`,
            video_call: `🎥 ${Name} wants to video chat`,
          }[facts.type as string] ?? `💬 ${Name} wants to text`,
          body: "Tap to say when you’re free.",
          open: "home",
          channel: "talk",
          tag: "talk",
          ttl: 12 * HOUR,
        };
      case "reply":
        return { ...reply(facts, Name, name), open: "home", channel: "talk", tag: "reply", ttl: 2 * HOUR };
      case "sleep":
        return {
          title: `🌙 ${Name} is going to sleep`,
          body: "Their side of the screen is dark now.",
          open: "home",
          channel: "quiet",
          tag: "sleep",
          ttl: 6 * HOUR,
        };
      case "nudge":
        return nudge(facts, Name, today);
      case "answer":
        return facts.both
          ? {
            title: "🔓 Both answers are in",
            body: `Tap to read what ${name} said.`,
            open: "question",
            channel: "daily",
            tag: "answer",
            ttl: today,
          }
          : {
            title: `💭 ${Name} answered today’s question`,
            body: clean(facts.question) ? `“${clean(facts.question)}” Answer to see theirs.` : "Answer to see theirs.",
            open: "question",
            channel: "daily",
            tag: "answer",
            ttl: today,
          };
      case "photo":
        return facts.both
          ? {
            title: "🔓 Both photos are in",
            body: `Tap to see ${name}’s.`,
            open: "photo",
            channel: "daily",
            tag: "photo",
            ttl: today,
          }
          : {
            title: `📸 ${Name} added today’s photo`,
            body: "Add yours to see it.",
            open: "photo",
            channel: "daily",
            tag: "photo",
            ttl: today,
          };
      case "used":
        return {
          title: `🤝 ${Name} used your promise`,
          body: clean(facts.text) ? `“${clean(facts.text)}” Time to keep it.` : "Time to keep it.",
          open: "promise",
          channel: "messages",
          tag: `used:${facts.id}`,
          ttl: 7 * DAY,
        };
      case "reaction":
        return {
          title: `${clean(facts.emoji) || "💖"} ${Name} reacted to your photo`,
          body: "Tap to see it.",
          open: "photo",
          channel: "quiet",
          tag: "reaction",
          ttl: DAY,
        };
      case "mood":
        return mood(facts, Name);
      case "turn":
        return turn(facts, Name, today);
      case "visit":
        return {
          title: `🧳 You meet ${name} tomorrow`,
          body: "Only one more sleep.",
          open: "visit",
          channel: "days",
          tag: "visit",
          ttl: 12 * HOUR,
        };
      case "after":
        return {
          title: `💞 How was your time with ${name}?`,
          body: "Keep a photo or a few words, or say you’re still together.",
          open: "visit",
          channel: "days",
          tag: "visit",
          ttl: DAY,
        };
      case "date":
        return date(facts, Name, name);
      default:
        return null;
    }
  })();
  if (!message) return null;

  // An answer to a question they just asked may always ring.
  if (claim.quiet && claim.kind !== "reply") message.channel = "quiet";
  return message;
}

function love(facts: Claim["facts"], Name: string, name: string): Message {
  const count = Number(facts.count) || 1;
  // The first one rings. More of the same soon after only change the number.
  const channel: Channel = count > 1 ? "quiet" : "love";
  const text = clean(facts.text);
  switch (facts.type) {
    case "Kiss":
      return {
        title: count > 1 ? `😘 ${count} kisses from ${name}` : `😘 A kiss from ${name}`,
        body: count > 1 ? "Tap to catch them." : "Tap to catch it.",
        open: "home",
        channel,
        tag: "Kiss",
        ttl: DAY,
      };
    case "Hug":
      return {
        title: count > 1 ? `🤗 ${count} hugs from ${name}` : `🤗 A hug from ${name}`,
        body: "Hug back when you can.",
        open: "home",
        channel,
        tag: "Hug",
        ttl: DAY,
      };
    case "Sorry":
      return {
        title: `🥺 ${Name} says sorry`,
        body: "Send a hug back when you’re ready.",
        open: "home",
        channel,
        tag: "Sorry",
        ttl: DAY,
      };
    case "Note":
      return {
        title: `${clean(facts.emoji) || "💌"} A note from ${name}`,
        body: text || "Tap to read it.",
        open: "home",
        channel: "messages",
        tag: `note:${facts.id}`,
        ttl: 7 * DAY,
      };
    case "Promise":
      return {
        title: `🤝 ${Name} made you a promise`,
        body: text || "Tap to see it.",
        open: "home",
        channel: "messages",
        tag: `promise:${facts.id}`,
        ttl: 7 * DAY,
      };
    default:
      return {
        title: `💗 Something sweet from ${name}`,
        body: "Tap to see it.",
        open: "home",
        channel,
        tag: "love",
        ttl: DAY,
      };
  }
}

function reply(facts: Claim["facts"], Name: string, name: string): Pick<Message, "title" | "body"> {
  const act = { call: "Call", video_call: "Video call" }[facts.type as string] ?? "Text";
  switch (facts.answer) {
    case "yes":
      return { title: `💚 ${Name} said okay`, body: `${act} ${name} now.` };
    case "give_me_10":
      return { title: `⏳ ${Name} needs 10 minutes`, body: "Almost there." };
    case "soon":
      return { title: `⏳ ${Name} will be free in a bit`, body: "Your request got through." };
    case "tonight":
      return { title: `🌙 ${Name} said tonight`, body: "Keep some time for each other." };
    case "cant_today":
      return { title: `💛 ${Name} can’t today`, body: "Leave a voice note for later?" };
    default:
      return { title: `💛 ${Name} can’t right now`, body: "Leave a voice note for later?" };
  }
}

function mood(facts: Claim["facts"], Name: string): Message {
  const [emoji, body] = {
    Angry: ["💢", "Ask what happened, or send a hug."],
    Devastated: ["💔", "Call when you can. A hug helps too."],
  }[facts.mood as string] ?? ["💙", "Send a hug or a few kind words."];
  return {
    title: `${emoji} ${Name} feels ${String(facts.mood ?? "sad").toLowerCase()}`,
    body,
    open: "partner",
    channel: "love",
    tag: "mood",
    ttl: 6 * HOUR,
  };
}

/** The evening reminder: theirs is in, and locked until yours is. */
function turn(facts: Claim["facts"], Name: string, ttl: number): Message {
  const question = clean(facts.question);
  const both = question !== "" && facts.photo;
  return {
    title: both
      ? `🔒 ${Name}’s answer and photo are waiting`
      : `🔒 ${Name}’s ${question ? "answer" : "photo"} is waiting`,
    body: both ? "Add yours to see them." : question ? `“${question}” Answer to see it.` : "Add yours to see it.",
    open: question ? "question" : "photo",
    channel: "daily",
    tag: "turn",
    ttl,
  };
}

function date(facts: Claim["facts"], Name: string, name: string): Message {
  const years = Number(facts.years) || 0;
  const together = `${years} ${years === 1 ? "year" : "years"} together`;
  const [title, body] = ((): [string, string] => {
    if (facts.date === "birthday") {
      if (facts.mine) return ["🎉 Happy birthday!", `${Name} brought balloons. Tap to see them.`];
      return facts.tomorrow
        ? [`🎂 ${Name}’s birthday is tomorrow`, "There’s still time to plan something."]
        : [`🎂 It’s ${name}’s birthday`, "Be the first to say it."];
    }
    if (facts.date === "anniversary") {
      if (facts.tomorrow) {
        return ["🥂 Your anniversary is tomorrow", years > 0 ? `${together}.` : "The first of many."];
      }
      return years > 0
        ? [`🥂 ${together} today`, "Happy anniversary to you two."]
        : ["🥂 Happy anniversary!", "Here’s to you two."];
    }
    return [`✨ Today: ${clean(facts.title) || "a special day"}`, `Celebrate it with ${name}.`];
  })();
  return {
    title,
    body,
    open: facts.tomorrow ? "dates" : "home",
    channel: "days",
    tag: `date:${facts.id}`,
    ttl: 12 * HOUR,
  };
}

function nudge(facts: Claim["facts"], Name: string, ttl: number): Message {
  const question = clean(facts.question);
  return {
    title: `👀 ${Name} is waiting for you`,
    body: question && facts.photo
      ? "Today’s question and photo are still open."
      : question
      ? `Today’s question: “${question}”`
      : "Today’s photo is still missing.",
    open: question ? "question" : "photo",
    channel: "daily",
    tag: "nudge",
    ttl,
  };
}
