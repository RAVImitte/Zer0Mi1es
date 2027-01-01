import { createClient } from "@supabase/supabase-js";
import { Firebase } from "./fcm.ts";
import type { Post } from "./handler.ts";

function secret(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set`);
  return value;
}

/** Past every row's protection, so only for what claim_push and its like return. */
export const db = createClient(secret("SUPABASE_URL"), secret("SUPABASE_SERVICE_ROLE_KEY"), {
  auth: { persistSession: false, autoRefreshToken: false },
});

const firebase = new Firebase(JSON.parse(secret("FIREBASE_SERVICE_ACCOUNT")));

export const post: Post = {
  send: (token, message) => firebase.send(token, message),
  async dropDevices(tokens) {
    const { error } = await db.rpc("drop_dead_devices", { p_tokens: tokens });
    if (error) console.error(`drop_dead_devices ${error.code}`);
  },
};
