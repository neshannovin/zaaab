/// <reference path="../pb_data/types.d.ts" />
// =====================================================================
//  Shavix 5.1 – «world_presence»: who is on which world right now, and the
//  weekly XP used by the leaderboard. Written only through the routes in
//  pb_hooks/shavix_worlds.pb.js (no direct client access).
// =====================================================================
migrate((app) => {
  const users = app.findCollectionByNameOrId("users");
  const col = new Collection({
    type: "base",
    name: "world_presence",
    listRule: null,
    viewRule: null,
    createRule: null,
    updateRule: null,
    deleteRule: null,
    fields: [
      { name: "user", type: "relation", required: true, collectionId: users.id, maxSelect: 1, cascadeDelete: true },
      { name: "name", type: "text", max: 80 },
      { name: "avatar", type: "text", max: 16 },
      { name: "world", type: "text", max: 24 },
      { name: "suit", type: "number", min: 0, max: 7 },
      { name: "wxp", type: "number", min: 0 },
      { name: "streak", type: "number", min: 0 },
      { name: "week", type: "number" },
      { name: "seen", type: "number" },
    ],
    indexes: [
      "CREATE UNIQUE INDEX idx_world_presence_user ON world_presence (user)",
      "CREATE INDEX idx_world_presence_world ON world_presence (world, seen)",
      "CREATE INDEX idx_world_presence_week ON world_presence (week, wxp)",
    ],
  });
  app.save(col);
}, (app) => {
  try {
    app.delete(app.findCollectionByNameOrId("world_presence"));
  } catch (_) {}
});
