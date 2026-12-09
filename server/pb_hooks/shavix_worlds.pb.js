/// <reference path="../pb_data/types.d.ts" />
// =====================================================================
//  Shavix 5.1 – presence on the 19 worlds + weekly leaderboard.
//   POST /api/shavix/world/presence   {world,name,avatar,suit,wxp,streak}
//   POST /api/shavix/world/leave      {world}
//   GET  /api/shavix/world/here/{world}          → {items:[…]}
//   GET  /api/shavix/world/stats                 → {counts:{world:n}}
//   GET  /api/shavix/world/leaderboard?scope=week|friends&ids=a,b
//                                                → {top:[…], me:{rank,wxp}}
//  A traveller counts as «here» for 3 minutes after the last heartbeat
//  (the app pings every 60 s). Emails are never returned.
// =====================================================================

routerAdd("POST", "/api/shavix/world/presence", (e) => {
  const lib = require(`${__hooks}/shavix_lib.js`);
  const b = lib.body(e);
  const world = String(b.world || "").slice(0, 24);
  if (!/^[a-z]{2,24}$/.test(world)) throw new BadRequestError("bad_world");
  const now = Date.now();
  const week = Math.floor(now / (7 * 86400000));
  let rec;
  try {
    rec = e.app.findFirstRecordByFilter("world_presence", "user = {:u}", { u: e.auth.id });
  } catch (_) {
    rec = new Record(e.app.findCollectionByNameOrId("world_presence"));
    rec.set("user", e.auth.id);
  }
  rec.set("name", String(b.name || lib.displayName(e.auth)).slice(0, 80));
  rec.set("avatar", String(b.avatar || "").slice(0, 16));
  rec.set("world", world);
  rec.set("suit", Math.max(0, Math.min(7, parseInt(b.suit || 0, 10) || 0)));
  rec.set("wxp", Math.max(0, Math.min(1000000, parseInt(b.wxp || 0, 10) || 0)));
  rec.set("streak", Math.max(0, Math.min(10000, parseInt(b.streak || 0, 10) || 0)));
  rec.set("week", week);
  rec.set("seen", now);
  e.app.save(rec);
  return e.json(200, { ok: true });
}, $apis.requireAuth("users"));

routerAdd("POST", "/api/shavix/world/leave", (e) => {
  try {
    const rec = e.app.findFirstRecordByFilter("world_presence", "user = {:u}", { u: e.auth.id });
    rec.set("world", "");
    e.app.save(rec);
  } catch (_) {}
  return e.json(200, { ok: true });
}, $apis.requireAuth("users"));

routerAdd("GET", "/api/shavix/world/here/{world}", (e) => {
  const world = String(e.request.pathValue("world") || "");
  const since = Date.now() - 180000;
  const recs = e.app.findRecordsByFilter("world_presence", "world = {:w} && seen > {:s} && user != {:me}", "-seen", 30, 0, { w: world, s: since, me: e.auth.id });
  const items = [];
  for (let i = 0; i < recs.length; i++) {
    const r = recs[i];
    items.push({ user: r.getString("user"), name: r.getString("name"), avatar: r.getString("avatar"), world: world, suit: r.getInt("suit"), wxp: r.getInt("wxp"), streak: r.getInt("streak") });
  }
  return e.json(200, { items: items });
}, $apis.requireAuth("users"));

routerAdd("GET", "/api/shavix/world/stats", (e) => {
  const since = Date.now() - 180000;
  const recs = e.app.findRecordsByFilter("world_presence", "world != '' && seen > {:s}", "", 5000, 0, { s: since });
  const counts = {};
  for (let i = 0; i < recs.length; i++) {
    const w = recs[i].getString("world");
    counts[w] = (counts[w] || 0) + 1;
  }
  return e.json(200, { counts: counts });
}, $apis.requireAuth("users"));

routerAdd("GET", "/api/shavix/world/leaderboard", (e) => {
  const lib = require(`${__hooks}/shavix_lib.js`);
  const scope = lib.query(e, "scope") === "friends" ? "friends" : "week";
  const week = Math.floor(Date.now() / (7 * 86400000));
  let filter = "week = {:wk}";
  const params = { wk: week };
  if (scope === "friends") {
    const ids = lib.query(e, "ids").split(",").map((x) => x.trim()).filter((x) => /^[a-z0-9]{5,20}$/.test(x)).slice(0, 50);
    ids.push(e.auth.id);
    const parts = [];
    for (let i = 0; i < ids.length; i++) {
      parts.push("user = {:u" + i + "}");
      params["u" + i] = ids[i];
    }
    filter += " && (" + parts.join(" || ") + ")";
  }
  const recs = e.app.findRecordsByFilter("world_presence", filter, "-wxp", 50, 0, params);
  const top = [];
  let me = { rank: 0, wxp: 0 };
  for (let i = 0; i < recs.length; i++) {
    const r = recs[i];
    const row = { user: r.getString("user"), name: r.getString("name"), avatar: r.getString("avatar"), wxp: r.getInt("wxp"), rank: i + 1 };
    top.push(row);
    if (row.user === e.auth.id) me = { rank: i + 1, wxp: row.wxp };
  }
  return e.json(200, { top: top, me: me });
}, $apis.requireAuth("users"));
