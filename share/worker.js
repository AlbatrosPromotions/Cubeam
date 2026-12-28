// Takes in the anonymous data of people who have agreed, adds it up, and shows the sums to the author. Runs on Cloudflare Workers with a D1 database.
// It keeps no address, no hour and no packet, and it logs nothing. It has no secrets either: the way in is a link that the author's own bot asks for.
import { HEAVIEST, read } from "./rules.js";
import { closed, results } from "./page.js";

const LINK = 10 * 60_000, VISIT = 7 * 86_400_000;
/** Lines of one day. Cloudflare's free plan writes 100,000 rows, and whoever fills this up must not lock the author out as well. */
const DAILY = 40_000;
const day = (n = 0, now = Date.now()) => new Date(now - n * 86_400_000).toISOString().slice(0, 10);

export default {
  async fetch(request, env) {
    const { pathname, searchParams, origin } = new URL(request.url), at = `${request.method} ${pathname}`;
    if (at === "POST /hisob") return take(request, env);
    if (at === "GET /") return (await isIn(request, env)) ? results(env.DB, searchParams.get("oy")) : closed(401);
    if (at === "GET /kirish") return closed(200, true);
    if (["POST /kirish", "POST /chiqish"].includes(at)) {
      // Only this site's own pages may ask for these.
      if (request.headers.get("origin") !== origin) return say(403);
      return pathname === "/kirish" ? enter(request, env) : leave(request, env);
    }
    return say(404);
  },
};

// MARK: From the app

async function take(request, env) {
  if (Number(request.headers.get("content-length") ?? 0) > HEAVIEST) return say(413);
  if (await isTooMuch(env.PER_PERSON, who(request)) || await isTooMuch(env.ALTOGETHER, "all")) return say(429);
  const text = await words(request);
  if (text === null) return say(413);
  let packet;
  try { packet = read(JSON.parse(text)); } catch { return say(400); }
  if (!packet) return say(400);
  // The app sends the very same packet again later, so nobody's figures are lost.
  if ((await env.DB.prepare("SELECT TOTAL(lines) AS n FROM packets WHERE day = ?1").bind(day()).first()).n + packet.facts.length > DAILY) return say(503);
  await keep(env.DB, packet);
  return say(200);
}
/** The text of a request, or null as soon as it is too long, whatever its header says. */
async function words(request) {
  const all = [];
  let length = 0;
  for await (const part of request.body ?? []) {
    if ((length += part.length) > HEAVIEST) return null;
    all.push(part);
  }
  return new Blob(all).text();
}
/** All of it or nothing, and a packet that has been here before changes nothing. */
async function keep(db, { id, month, terms, facts }) {
  await db.batch([
    db.prepare("INSERT OR IGNORE INTO packets (id, day, lines) VALUES (?1, ?2, ?3)").bind(id, day(), facts.length),
    db.prepare(`INSERT INTO facts (month, terms, kind, a, b, macs, sum)
      SELECT ?1, ?4, json_extract(value, '$[0]'), json_extract(value, '$[1]'), json_extract(value, '$[2]'), json_extract(value, '$[3]'), json_extract(value, '$[4]')
      FROM json_each(?2) WHERE EXISTS (SELECT 1 FROM packets WHERE id = ?3 AND fresh = 1)
      ON CONFLICT (month, terms, kind, a, b) DO UPDATE SET macs = macs + excluded.macs, sum = sum + excluded.sum`).bind(month, JSON.stringify(facts), id, terms),
    db.prepare("UPDATE packets SET fresh = 0 WHERE id = ?1").bind(id),
    db.prepare("DELETE FROM packets WHERE day < ?1").bind(day(35)),
  ]);
}
/** Counted by Cloudflare for a minute and then forgotten. */
const isTooMuch = async (limit, key) => Boolean(limit && !(await limit.limit({ key })).success);
const who = (request) => request.headers.get("cf-connecting-ip") ?? "?";

// MARK: The author's way in

/** Asked for by the bot, through a door inside Cloudflare that nobody else can knock at. The key stands behind the #, so no server on the way sees it. */
export async function link(env) {
  const key = make(), now = Date.now();
  await env.DB.batch([
    env.DB.prepare("DELETE FROM doors WHERE until < ?1").bind(now),
    env.DB.prepare("INSERT INTO doors (print, kind, until) VALUES (?1, 'link', ?2)").bind(await print(key), now + LINK),
  ]);
  return `${env.ADDRESS}/kirish#${key}`;
}
async function enter(request, env) {
  // Not counted together with the packets: a flood of those must not keep the author out.
  if (await isTooMuch(env.PER_PERSON, "kirish " + who(request))) return say(429);
  const key = ((await words(request)) ?? "").slice(0, 100), now = Date.now();
  // Taking it away is the check, so it opens once.
  const was = await env.DB.prepare("DELETE FROM doors WHERE print = ?1 AND kind = 'link' AND until > ?2 RETURNING print").bind(await print(key), now).first();
  if (!was) return say(403);
  const visit = make();
  await env.DB.prepare("INSERT INTO doors (print, kind, until) VALUES (?1, 'visit', ?2)").bind(await print(visit), now + VISIT).run();
  return new Response(null, { status: 204, headers: { "set-cookie": cookie(visit, VISIT / 1000) } });
}
async function leave(request, env) {
  const key = visitor(request);
  if (key) await env.DB.prepare("DELETE FROM doors WHERE print = ?1").bind(await print(key)).run();
  return new Response(null, { status: 303, headers: { location: "/", "set-cookie": cookie("", 0) } });
}
async function isIn(request, env) {
  const key = visitor(request);
  return Boolean(key && (await env.DB.prepare("SELECT 1 FROM doors WHERE print = ?1 AND kind = 'visit' AND until > ?2").bind(await print(key), Date.now()).first()));
}
const cookie = (key, seconds) => `__Host-kirish=${key}; Path=/; Max-Age=${seconds}; Secure; HttpOnly; SameSite=Strict`;
const visitor = (request) => /(?:^|; )__Host-kirish=([\w-]{40,50})(?:;|$)/.exec(request.headers.get("cookie") ?? "")?.[1];
const make = () => btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
const print = async (key) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(key)))].map((b) => b.toString(16).padStart(2, "0")).join("");
const say = (status) => new Response(null, { status });
