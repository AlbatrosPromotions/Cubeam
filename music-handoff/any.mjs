// anything may be said at any moment: it must never break, never ask for a sound that is not there, and always fall silent. node any.mjs
import { Walk } from './walk.js'; import fs from 'fs'; const slots = JSON.parse(fs.readFileSync('slots.json')); let bad = 0, longest = 0; const say = ['clean', 'wait', 'erase', 'free', 'less', 'stop'];
for (let k = 0; k < 30000; k++) { const w = new Walk(k * 977 + 5), n = 20 + Math.random() * 400 | 0, told = []; let on = {};
  const step = (i) => { for (const [x, y] of w.step(Math.random() * 60)) { if (x === 'cut') { if (!on[y]) { bad++; if (bad < 6) console.log('cut of nothing', y, told.join(' ')); } } else { if (!slots[x]) { bad++; console.log('no slot', x); } if (x.length === 1 && x !== 'Z') on = { [x]: 1 }; } } };
  for (let i = 0; i < n; i++) { if (Math.random() < .04) { const s = say[Math.random() * 6 | 0]; told.push(i + s); 'clean wait erase'.includes(s) ? w[s]() : w.end(s); } step(i); }
  w.end(['free', 'less', 'stop'][k % 3]); let i = 0; while (!w.sleeps && i < 1000) { step(i); i++; } longest = Math.max(longest, i); if (i >= 1000) { bad++; if (bad < 6) console.log('never silent', told.join(' ')); } }
console.log({ bad, longest: (longest / 7.5).toFixed(1) + ' s from the end to silence' });
