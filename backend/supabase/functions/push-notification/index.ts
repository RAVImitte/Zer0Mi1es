import { handle } from "./handler.ts";
import { db, post } from "./server.ts";

Deno.serve((request) =>
  handle(request, {
    async whoIs(token) {
      const { data } = await db.auth.getUser(token);
      return data.user?.id ?? null;
    },
    async claim(sender, table, type, reply) {
      const { data, error } = await db.rpc("claim_push", {
        p_sender: sender,
        p_table: table,
        p_type: type,
        p_ack: reply,
      });
      if (error) throw new Error(`claim_push ${error.code}`);
      return data;
    },
    ...post,
  })
);
