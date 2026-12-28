// The results, only for the author. Drawn here, without a script or a picture from anywhere else.
import { app, isListed } from "./rules.js";

const STYLE = `:root{color-scheme:light dark;--room:radial-gradient(1200px 900px at 60% 20%,light-dark(#dde7fb,#1d3063) 0%,light-dark(#c8d6f3,#121d3e) 50%,light-dark(#a9beeb,#0a1024) 100%);--ink:light-dark(#0f1c3f,#f2f6ff);--soft:light-dark(#4a5570,#aab4cc);--sheet:light-dark(#fdfdfe,#1c2130);--edge:light-dark(rgb(0 0 0/.05),rgb(255 255 255/.09));--line:light-dark(rgb(16 32 84/.10),rgb(190 210 255/.12));--bar:light-dark(#1c4fd6,#85b0fa);--pale:light-dark(#b9cbf3,#34496f);--on:light-dark(#2e3d66,#b4c4ea);--pill:light-dark(rgb(255 255 255/.46),rgb(170 195 255/.12))}
*{box-sizing:border-box;margin:0;min-width:0}body{min-height:100vh;font:14px/1.4 -apple-system,system-ui,sans-serif;color:var(--ink);-webkit-font-smoothing:antialiased;background:light-dark(#bccdf1,#0e1830) var(--room) fixed}
main{max-width:1280px;margin:auto;padding:26px 40px 40px}a{color:inherit;text-decoration:none}
header{display:flex;align-items:center;gap:10px;font-size:15px}header b{font-size:18px;font-weight:620;letter-spacing:-.01em}
.month{margin-left:auto;display:flex;align-items:center;height:34px;border-radius:17px;background:var(--pill);font-weight:500}.month a,.month i{font-style:normal;color:var(--on);width:34px;line-height:34px;text-align:center}.month i{opacity:.35}
button{font:inherit;font-weight:500;color:var(--on);background:none;border:0;padding:8px 4px 8px 8px;cursor:pointer}
.top{display:flex;flex-wrap:wrap;align-items:flex-end;gap:20px 56px;margin:30px 0 26px}.top h1{font-size:56px;line-height:1;font-weight:640;letter-spacing:-.025em;margin-right:12px}
.top b{display:block;font-size:24px;font-weight:620;letter-spacing:-.015em;line-height:1.2}.top span{color:var(--on)}
.grid{display:grid;grid-template-columns:1fr 1fr;gap:16px}.sheet{background:var(--sheet);border:1px solid var(--edge);border-radius:18px;padding:22px 24px 18px}.wide{grid-column:1/-1}.side{display:grid;gap:16px;align-content:start}
h2{font-size:18px;font-weight:620;letter-spacing:-.01em;line-height:1.25}h2+p{color:var(--soft);margin-top:2px}
table{width:100%;border-collapse:collapse;margin-top:12px;table-layout:fixed}th{font-weight:500;font-size:13px;color:var(--soft);text-align:left;padding:5px 0}td{height:38px;border-top:1px solid var(--line);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;padding:0 12px 0 0}td:first-child{font-weight:500}
.n{text-align:right;font-variant-numeric:tabular-nums;padding-right:0}.p{color:var(--soft)}
.b{display:flex;align-items:center;gap:9px;font-variant-numeric:tabular-nums}.b svg,.two{height:10px;display:block}.two{width:100%}
rect{fill:var(--bar)}rect.q{fill:var(--pale)}
.key{display:flex;gap:18px;color:var(--soft);font-size:13px;margin-top:4px}.key span:before{content:"";display:inline-block;width:10px;height:10px;border-radius:3px;margin-right:7px;background:var(--bar)}.key span+span:before{background:var(--pale)}
.foot{color:var(--soft);margin-top:12px;padding-top:12px;border-top:1px solid var(--line)}
.three{display:grid;grid-template-columns:repeat(3,1fr);gap:30px;margin-top:14px}h3{font-size:13px;font-weight:500;color:var(--soft);margin-bottom:6px}.three p{display:flex;justify-content:space-between;gap:8px;line-height:30px}.three em{font-style:normal;font-variant-numeric:tabular-nums}.three svg{display:block;width:100%;height:6px;margin-bottom:13px}
.shut{display:grid;place-content:center;gap:10px;min-height:100vh;text-align:center;padding:24px}.shut h1{font-size:28px;font-weight:640;letter-spacing:-.02em}.shut p{color:var(--on)}
@media(max-width:860px){main{padding:20px 16px 32px}.grid{grid-template-columns:1fr}.three{grid-template-columns:1fr}.top h1{font-size:42px;width:100%}td{height:auto;padding-top:9px;padding-bottom:9px}td:first-child,.p{white-space:normal;overflow-wrap:anywhere}.wide th{width:27%}.wide th:nth-child(2){width:auto}.wide th:nth-child(n+3){width:19%}.wide .b{justify-content:flex-end;padding-right:8px}.wide .b svg{display:none}}`;

const MONTHS = ["Yanvar", "Fevral", "Mart", "Aprel", "May", "Iyun", "Iyul", "Avgust", "Sentabr", "Oktabr", "Noyabr", "Dekabr"];
const LISTS = { large: "Katta fayllar", agents: "AI agentlar", developer: "Dasturçi axlati", apps: "Ilovalar", copies: "Bir xil fayllar", junk: "Keraksiz fayllar", freezer: "Muzlatgiç" };
const REASONS = {
  outside: "Ruxsat etilgan joydan taşqarida", protected: "Himoyalangan joy", missing: "Allaqaçon öçirilgan", notWorktree: "Loyiha nusxasi emas", changed: "Tekşiruvdan keyin özgargan", running: "Ilova oçiq",
  notClosed: "Ilova yopilmadi", permission: "macOS ruxsat bermadi", password: "Parol kiritilmadi", tool: "Tegişli dastur öçira olmadi", inUse: "Hozir işlatilmoqda", taken: "Örnida yangi fayl bor", locked: "Himoyalangan joydan olingan", other: "Boşqa sabab",
};

const safe = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const count = (n) => String(n).replace(/\B(?=(\d{3})+$)/g, " ");
export function size(n) {
  let i = 0;
  while (n >= 999.5 && i < 4) { n /= 1000; i++; }
  return `${(n < 10 && i > 1 ? n.toFixed(1) : n.toFixed(0)).replace(".", ",").replace(",0", "")} ${["B", "KB", "MB", "GB", "TB"][i]}`;
}
const td = (x, k = "") => `<td${k && ` class="${k}"`}>${x}</td>`, th = (x, k = "", w = "") => `<th scope="col"${k && ` class="${k}"`}${w && ` width="${w}"`}>${x}</th>`;
const table = (heads, rows) => `<table><tr>${heads.join("")}</tr>${rows.map((r) => `<tr>${r.join("")}</tr>`).join("")}</table>`;
const line = (parts, width = "") => `<svg${width && ` width="${width}%"`} viewBox="0 0 100 10" preserveAspectRatio="none" aria-hidden="true">${parts.map(([x, w, k = ""]) => `<rect x="${x.toFixed(2)}" width="${w.toFixed(2)}" height="10"${k && ` class="${k}"`}/>`).join("")}</svg>`;
const bar = (n, most) => `<div class="b">${line([[0, 100]], ((n / most) * 80).toFixed(1))}<span>${count(n)}</span></div>`;
const nothing = `<p class="foot">Hali maʼlumot yöq</p>`;
/** With fewer Macs than this the author would know whose apps they are, and people were told that it does not show who they are. */
export const FEW = 3;
const hidden = `<p class="foot">Nomlar kamida ${FEW} ta Macʼdan maʼlumot kelgaç körinadi</p>`;

/** One month, whatever the terms it was sent under. Every name on it is from the public list or from the tables above. */
export async function results(db, asked) {
  const { results: all } = await db.prepare("SELECT DISTINCT month FROM facts WHERE kind = 'mac' ORDER BY month").all(), months = all.map((r) => r.month);
  const month = months.includes(asked) ? asked : months.at(-1) ?? new Date().toISOString().slice(0, 7), at = months.indexOf(month);
  const [few, apps, folders, told] = (await db.batch([
    db.prepare("SELECT kind, a, b, SUM(macs) AS macs, SUM(sum) AS sum FROM facts WHERE month = ?1 AND kind IN ('mac', 'chip', 'macos', 'full', 'others', 'found', 'freed', 'failed') GROUP BY kind, a, b").bind(month),
    db.prepare(`SELECT a, SUM(macs) AS macs, (SELECT SUM(f.sum) FROM facts f WHERE f.month = ?1 AND f.kind = 'folder' AND f.a = facts.a) AS sum FROM facts WHERE month = ?1 AND kind = 'app' GROUP BY a ORDER BY macs DESC, sum DESC, a LIMIT 25`).bind(month),
    db.prepare("SELECT a, b, SUM(macs) AS macs, SUM(sum) AS sum FROM facts WHERE month = ?1 AND kind = 'folder' GROUP BY a, b ORDER BY macs DESC, sum DESC LIMIT 1500").bind(month),
    db.prepare("SELECT COUNT(DISTINCT a) AS n FROM facts WHERE month = ?1 AND kind = 'app'").bind(month),
  ])).map((r) => r.results);
  const of = (kind) => few.filter((r) => r.kind === kind), sum = (kind, k = "sum") => of(kind).reduce((n, r) => n + r[k], 0), one = (kind, a) => of(kind).find((r) => r.a === a)?.sum ?? 0;
  const macs = sum("mac", "macs"), isFew = macs > 0 && macs < FEW, name = (id) => safe(app(id)?.name ?? id);

  // Folders that bear an app's inner name are known by it. The others are news for the atlas until it lists them.
  const news = folders.filter((f) => { const a = app(f.a); return a && !isListed(f.b, a) && !a.ids.some((i) => f.b.toLowerCase().includes(i)); }).slice(0, 25);
  const lists = Object.keys(LISTS).map((a) => ({ a, found: one("found", a), freed: one("freed", a) })).filter((l) => l.found || l.freed).sort((x, y) => y.found - x.found);
  const widest = Math.max(1, ...lists.map((l) => Math.max(l.found, l.freed)));
  const why = Object.entries(of("failed").reduce((all, r) => ({ ...all, [r.b]: (all[r.b] ?? 0) + r.macs }), {})).sort((x, y) => y[1] - x[1]);
  const tenths = [["90% dan köp", ["9"]], ["70–90%", ["7", "8"]], ["70% dan kam", ["0", "1", "2", "3", "4", "5", "6"]]].map(([t, some]) => [t, of("full").filter((r) => some.includes(r.a)).reduce((n, r) => n + r.macs, 0)]).filter(([, n]) => n);
  const share = (kind, tidy) => Object.entries(of(kind).reduce((all, r) => ({ ...all, [tidy(r.a)]: (all[tidy(r.a)] ?? 0) + r.macs }), {})).sort((x, y) => y[1] - x[1]).slice(0, 8);
  const three = [["Çip", share("chip", (a) => a.replace("Apple ", ""))], ["macOS", share("macos", (a) => a.split(".")[0] + ".")].map((x, i) => (i ? x.map(([k, n]) => [k.slice(0, -1), n]) : x)), ["Diskning tölgani", tenths]];
  const step = (n, sign, label) => (months[n] ? `<a href="/?oy=${months[n]}" aria-label="${label}">${sign}</a>` : `<i aria-hidden="true">${sign}</i>`);

  return html(200, `<main><header><b>Natijalar</b><nav class="month">${step(at - 1, "‹", "Oldingi oy")}${MONTHS[month.slice(5) - 1]} ${month.slice(0, 4)}${step(at < 0 ? -1 : at + 1, "›", "Keyingi oy")}</nav><form method="post" action="/chiqish"><button>Çiqiş</button></form></header>
<div class="top"><h1>${count(macs)} ta Mac</h1><div><b>${size(sum("found"))}</b><span>topildi</span></div><div><b>${size(sum("freed"))}</b><span>böşadi</span></div><div><b>${count(sum("failed", "macs"))} ta</b><span>öçmay qoldi</span></div></div>
<div class="grid">
<section class="sheet wide"><h2>Atlasda yöq papkalar</h2><p>Tekşirilgaç atlasga qöşiladi. Ungaça tozalaşga taʼsir qilmaydi.</p>${isFew ? hidden : news.length ? table([th("Ilova", "", "18%"), th("Papka"), th("Neçta Macʼda", "", "22%"), th("Örtaça hajmi", "n", "12%")], news.map((f) => [td(name(f.a)), td(safe(f.b), "p"), td(bar(f.macs, Math.max(macs, f.macs))), td(size(f.sum / f.macs), "n")])) : nothing}</section>
<section class="sheet"><h2>Ilovalar</h2>${isFew ? hidden : apps.length ? table([th("Ilova", "", "36%"), th("Neçta Macʼda"), th("Örtaça joyi", "n", "20%")], apps.map((r) => [td(name(r.a)), td(bar(r.macs, Math.max(macs, r.macs))), td(r.sum ? size(r.sum / r.macs) : "—", "n")])) : nothing}<p class="foot">${!isFew && told[0].n > apps.length ? `Yana ${count(told[0].n - apps.length)} ta ilova. ` : ""}Nomsiz sanalgani: ${count(one("others", "apps"))} ta ilova, ${count(one("others", "folders"))} ta papka</p></section>
<div class="side"><section class="sheet"><h2>Bölimlar</h2>${lists.length ? `<div class="key"><span>Böşadi</span><span>Topildi, joyida qoldi</span></div>` + table([th("Bölim", "", "28%"), th(""), th("Topildi", "n", "17%"), th("Böşadi", "n", "17%")], lists.map((l) => [td(LISTS[l.a]), td(line([[0, (l.freed / widest) * 100], [(l.freed / widest) * 100 + 0.6, (Math.max(0, l.found - l.freed) / widest) * 99, "q"]]).replace("<svg", `<svg class="two"`)), td(size(l.found), "n"), td(size(l.freed), "n")])) : nothing}</section>
<section class="sheet"><h2>Öçmay qolgani</h2>${why.length ? table([th("Sababi", "", "52%"), th("Neça marta")], why.map(([k, n]) => [td(REASONS[k] ?? REASONS.other), td(bar(n, why[0][1]))])) : nothing}</section>
<section class="sheet"><h2>Maclar</h2>${macs ? `<div class="three">${three.map(([t, l]) => `<div><h3>${t}</h3>${l.map(([n, c]) => `<p>${safe(n)}<em>${count(c)}</em></p>${line([[0, (c / Math.max(macs, c)) * 100]])}`).join("")}</div>`).join("")}</div>` : nothing}</section></div>
</div></main>`);
}

/** Without a link there is nothing to see. With one, the page hands its key over and goes on to the results. */
export function closed(status, enters = false) {
  const script = `const p=document.querySelector("p"),k=location.hash.slice(1);history.replaceState(null,"","/kirish");const no=()=>p.textContent="Havola eskirgan. Botga /natija yozib, yangisini oling.";k?fetch("/kirish",{method:"POST",body:k}).then(r=>r.ok?location.replace("/"):no(),no):no()`;
  return html(status, `<div class="shut"><h1>Cubeam natijalari</h1><p>${enters ? "Oçilmoqda" : "Kiriş uçun botga /natija yozing"}</p></div>`, enters ? script : "");
}
async function html(status, body, script = "") {
  const mark = async (s) => `'sha256-${btoa(String.fromCharCode(...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)))))}'`;
  return new Response(`<!DOCTYPE html><html lang="uz"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Natijalar</title><style>${STYLE}</style></head><body>${body}${script && `<script>${script}</script>`}</body></html>`, {
    status, headers: {
      "content-type": "text/html; charset=utf-8", "cache-control": "no-store", "referrer-policy": "same-origin", "x-robots-tag": "noindex", "x-content-type-options": "nosniff",
      "content-security-policy": `default-src 'none'; style-src ${await mark(STYLE)}; script-src ${script ? await mark(script) : "'none'"}; connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'`,
    },
  });
}
