// node --test share/*.test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { beforeEach, test } from "node:test";
import { FEW, results, size } from "./page.js";
import { app, isTemplate, MOST, read, TERMS } from "./rules.js";
import worker, { link } from "./worker.js";

/** D1 as far as the worker uses it, on the same engine. */
function pretend() {
  const db = new DatabaseSync(":memory:");
  db.exec(readFileSync(new URL("schema.sql", import.meta.url), "utf8"));
  const prepare = (sql, args = []) => ({
    bind: (...a) => prepare(sql, a),
    run: async () => { db.prepare(sql).run(...args); return { results: [] }; },
    all: async () => ({ results: db.prepare(sql).all(...args) }),
    first: async () => db.prepare(sql).get(...args) ?? null,
  });
  return {
    raw: db, prepare,
    batch: async (all) => {
      db.exec("BEGIN");
      try { const out = []; for (const s of all) out.push(await s.all()); db.exec("COMMIT"); return out; } catch (e) { db.exec("ROLLBACK"); throw e; }
    },
  };
}
let env;
beforeEach(() => { env = { DB: pretend(), ADDRESS: "https://x.dev" }; });

const month = new Date().toISOString().slice(0, 7);
let last = 0;
const packet = (facts, more = {}) => ({ v: 1, terms: 1, id: String(++last).padStart(32, "0"), month, facts, ...more });
const go = (path, init = {}) => worker.fetch(new Request("https://x.dev" + path, init), env);
const send = (p) => go("/hisob", { method: "POST", body: typeof p === "string" ? p : JSON.stringify(p) });
const stored = () => env.DB.raw.prepare("SELECT kind, a, b, macs, sum FROM facts ORDER BY kind, a, b").all().map((r) => Object.values(r).join(" ").replace(/\s+/g, " "));

test("figures of several Macs add up, and nothing of a single one stays", async () => {
  const facts = [["mac", "", "", 1, 0], ["app", "com.docker.docker", "", 1, 0], ["folder", "com.docker.docker", "~/Library/Containers/com.docker.docker", 1, 5_000_000_000], ["freed", "agents", "", 3, 700]];
  for (let i = 0; i < 3; i++) assert.equal((await send(packet(facts))).status, 200);
  assert.deepEqual(stored(), ["app com.docker.docker 3 0", "folder com.docker.docker ~/Library/Containers/com.docker.docker 3 15000000000", "freed agents 9 2100", "mac 3 0"]);
  const columns = ["facts", "packets", "doors"].map((t) => env.DB.raw.prepare(`SELECT name FROM pragma_table_info('${t}')`).all().map((r) => r.name).join());
  assert.deepEqual(columns, ["month,terms,kind,a,b,macs,sum", "id,day,fresh,lines", "print,kind,until"]);
});

test("one that arrives twice counts once", async () => {
  const p = packet([["mac", "", "", 1, 0]]);
  for (let i = 0; i < 3; i++) assert.equal((await send(p)).status, 200);
  assert.deepEqual(stored(), ["mac 1 0"]);
});

test("what does not fit is not stored", async () => {
  const bad = [
    ["app", "uz.company.secret", "", 1, 0], ["app", "com.docker.docker", "Aziz", 1, 0], ["version", "com.docker.docker", "4.1-aziz", 1, 0], ["folder", "com.docker.docker", "~/Library/Containers/com.docker.docker/Data/aziz", 1, 5],
    ["folder", "com.docker.docker", "~/Library/Caches/docker-aziz", 1, 5], ["folder", "com.docker.docker", "/Users/aziz/.docker", 1, 5], ["model", "<script>", "", 1, 0], ["model", "Aziz's MacBook", "", 1, 0], ["chip", "M1", "", 1, 0],
    ["mac", "", "", 2, 0], ["mac", "aziz", "", 1, 0], ["found", "home", "", 1, 5], ["found", "large", "", 1, 9e13], ["found", "large", "", 1, -5], ["found", "large", "", 1, 1.5], ["failed", "large", "Aziz.pdf", 1, 0], ["constructor", "", "", 1, 0], [["mac"], "", "", 1, 0], ["mac", "", ""], "mac", null,
  ];
  assert.equal((await send(packet(bad))).status, 400);
  assert.equal((await send(packet([...bad, ["chip", "Apple M3 Pro", "", 1, 0], ["chip", "Apple M4", "", 1, 0]]))).status, 200);
  assert.deepEqual(stored(), ["chip Apple M3 Pro 1 0"]);
});

test("only a packet of these days gets in", async () => {
  const facts = [["mac", "", "", 1, 0]];
  for (const p of ["{", "null", "[]", packet(facts, { v: 2 }), packet(facts, { terms: undefined }), packet(facts, { terms: 2 }), packet(facts, { terms: "1" }), packet(facts, { id: "aziz" }), packet(facts, { month: "2020-01" }), packet([]), packet(Array(MOST + 1).fill(facts[0]))]) assert.equal((await send(p)).status, 400, JSON.stringify(p).slice(0, 60));
  assert.equal((await send("x".repeat(400_001))).status, 413);
  // Without a word about its length.
  const long = new ReadableStream({ pull: (c) => c.enqueue(new Uint8Array(65_536).fill(32)) });
  assert.equal((await go("/hisob", { method: "POST", body: long, duplex: "half" })).status, 413);
  assert.equal((await go("/hisob")).status, 404);
  env.PER_PERSON = { limit: async () => ({ success: false }) };
  assert.equal((await send(packet(facts))).status, 429);
  assert.deepEqual(stored(), []);
  // Sent on the first of a month, made on the last day of the one before.
  assert.ok(read(packet(facts, { month: "2026-12" }), new Date("2027-01-02T10:00:00Z")));
  assert.equal(read(packet(facts, { month: "2026-12" }), new Date("2027-01-09T10:00:00Z")), null);
});

test("what was sent under other terms stays apart, and is counted once on the page", async () => {
  TERMS.push(2);
  try {
    const facts = [["mac", "", "", 1, 0], ["app", "com.docker.docker", "", 1, 0], ["freed", "large", "", 1, 5_000_000_000]];
    for (const terms of [1, 1, 2]) assert.equal((await send(packet(facts, { terms }))).status, 200);
    const rows = env.DB.raw.prepare("SELECT terms, kind, macs, sum FROM facts WHERE kind IN ('mac', 'freed') ORDER BY terms, kind").all().map((r) => Object.values(r).join(" "));
    assert.deepEqual(rows, ["1 freed 2 10000000000", "1 mac 2 0", "2 freed 1 5000000000", "2 mac 1 0"]);
    const text = await (await results(env.DB, month)).text();
    for (const s of ["3 ta Mac", "15 GB", "<span>3</span>"]) assert.ok(text.includes(s), s);
    assert.equal(text.match(/>Docker</g).length, 1);
    assert.ok(!text.includes("oy="), "one month is offered twice");
  } finally { TERMS.pop(); }
});

test("nobody fills up the day, nor the author's way in", async () => {
  env.DB.raw.exec(`INSERT INTO packets (id, day, lines) VALUES ('a', '${new Date().toISOString().slice(0, 10)}', 39999), ('b', '2020-01-01', 90000)`);
  const p = packet([["mac", "", "", 1, 0], ["chip", "Apple M4", "", 1, 0]]);
  assert.equal((await send(p)).status, 503);
  assert.deepEqual(stored(), []);
  assert.equal((await send(packet([["mac", "", "", 1, 0]]))).status, 200);
  // The first one comes again the day after and is taken.
  env.DB.raw.exec("UPDATE packets SET day = '2026-01-01'");
  assert.equal((await send(p)).status, 200);
  assert.deepEqual(stored(), ["chip Apple M4 1 0", "mac 2 0"]);
  env.ALTOGETHER = { limit: async () => ({ success: false }) };
  assert.equal((await send(packet([["mac", "", "", 1, 0]]))).status, 429);
  assert.equal((await go("/kirish", { method: "POST", body: (await link(env)).split("#")[1], headers: { origin: "https://x.dev" } })).status, 204);
});

test("no name of a folder takes long", () => {
  const began = performance.now();
  for (const rest of ["a".repeat(150) + "!", " Desktop Backup Files copy (2)", " a".repeat(70) + "(", ".-_ ".repeat(35) + "!"]) assert.ok(!isTemplate("~/Library/Caches/docker" + rest, app("com.docker.docker")), rest);
  assert.ok(performance.now() - began < 100);
});

test("folders are named the same way here and in the app", () => {
  for (const [id, path, name] of JSON.parse(readFileSync(new URL("cases.json", import.meta.url), "utf8"))) {
    if (name) assert.ok(isTemplate(name, app(id)), `${id} ${name}`);
    // What the app would not name is not taken under its full name either.
    else if (app(id)) assert.ok(!isTemplate(path, app(id)), `${id} ${path}`);
  }
});

test("the results open by a link from the bot, once", async () => {
  const mac = () => send(packet([["mac", "", "", 1, 0], ["app", "com.docker.docker", "", 1, 0], ["folder", "com.docker.docker", "~/.docker", 1, 900], ["others", "folders", "", 1, 1084], ["failed", "apps", "running", 2, 0]]));
  await mac();
  const shut = await go("/");
  assert.equal(shut.status, 401);
  assert.doesNotMatch(await shut.text(), /ta Mac/);

  const [page, key] = (await link(env)).split("#");
  assert.equal(page, "https://x.dev/kirish");
  assert.equal((await go("/kirish")).status, 200);
  const enter = (k, origin = "https://x.dev") => go("/kirish", { method: "POST", body: k, headers: { origin } });
  assert.equal((await enter("a".repeat(43))).status, 403);
  assert.equal((await enter(key, "https://evil.dev")).status, 403);
  const inside = await enter(key);
  assert.equal(inside.status, 204);
  assert.equal((await enter(key)).status, 403);
  const [cookie, ...rest] = inside.headers.get("set-cookie").split("; ");
  assert.deepEqual(rest, ["Path=/", "Max-Age=604800", "Secure", "HttpOnly", "SameSite=Strict"]);

  // One Mac alone: whose apps these are would be plain.
  const alone = await (await go("/", { headers: { cookie } })).text();
  for (const s of ["1 ta Mac", "1 084 ta papka", "Ilova oçiq", "Nomlar kamida 3 ta"]) assert.ok(alone.includes(s), s);
  assert.doesNotMatch(alone, /docker/i);
  for (let i = 1; i < FEW; i++) await mac();
  const open = await go("/", { headers: { cookie } }), text = await open.text();
  assert.equal(open.status, 200);
  for (const s of ["3 ta Mac", "Docker", "3 252 ta papka"]) assert.ok(text.includes(s), s);
  assert.doesNotMatch(text, /Nomlar kamida/);
  assert.equal(env.DB.raw.prepare("SELECT COUNT(*) AS n FROM doors WHERE print IN (?, ?)").get(key, cookie.split("=")[1]).n, 0);

  assert.equal((await go("/chiqish", { method: "POST", headers: { cookie, origin: "https://x.dev" } })).status, 303);
  assert.equal((await go("/", { headers: { cookie } })).status, 401);
});

test("an old link is of no use", async () => {
  const key = (await link(env)).split("#")[1];
  env.DB.raw.exec("UPDATE doors SET until = 1");
  assert.equal((await go("/kirish", { method: "POST", body: key, headers: { origin: "https://x.dev" } })).status, 403);
});

test("sizes read like in the app", () => assert.deepEqual([0, 950, 52_000_000, 9_640_000_000, 142e9, 1.4e12].map(size), ["0 B", "950 B", "52 MB", "9,6 GB", "142 GB", "1,4 TB"]));
