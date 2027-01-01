import { db, post } from "../push-notification/server.ts";
import { remind } from "./handler.ts";

Deno.serve((request) =>
  remind(request, {
    async claim(secret) {
      const { data, error } = await db.rpc("claim_reminders", { p_secret: secret });
      if (error) throw new Error(`claim_reminders ${error.code}`);
      return data;
    },
    ...post,
  })
);
