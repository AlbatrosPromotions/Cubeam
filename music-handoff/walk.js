// The clean-up piece, part after part. Nobody knows when a clean-up will be over, so nothing here waits for a guess to come true:
// every part ends well at many places, and the three notes before each landing are answered by F (still at work) or F sharp (there is room).
//   O the answer to the button | C, V the way, calm | R the rise | P, G the peak | K the question | N, S the light, long and short | E a quiet end | Z the second button
// It is asked for a sixteenth of a bar at a time, 6400 samples at 48 kHz.
export const STEP = 6400 / 48000, BAR = 16;
const LEN = { O: 8, C: 128, V: 128, R: 32, P: 128, G: 128, K: 16, N: 80, S: 48, E: 16 }, CALM = 'CV', PEAK = 'PG';
export class Walk {
  constructor(seed = Math.random() * 2 ** 32) { this.seed = seed >>> 0; this.now = null; this.rest = 1e6; this.quiet(); }
  quiet() { this.work = 'none'; this.peaks = 0; this.calm = this.chance() < .3 ? 'V' : 'C'; this.peak = this.chance() < .4 ? 'G' : 'P'; }
  chance() { this.seed = (this.seed * 1664525 + 1013904223) % 2 ** 32; return this.seed / 2 ** 32; }
  get sleeps() { return !this.now && !this.wish; }
  // ---- what happens in the app
  clean() { this.quiet(); this.work = 'clean'; this.wish = 'O'; }                         // "Tozala": things go to the Trash
  wait() { if ('clean erase'.includes(this.work)) this.work = 'wait'; }                   // they lie there, and the person is asked
  erase() { const fresh = !this.now || 'ENS'.includes(this.now.seg); this.work = 'erase'; this.peaks = 0; if (fresh) { this.wish = 'O'; this.straight = true; } else this.push = true; }
  end(how) { this.work = how; if (how === 'stop' && this.now) this.wish = 'E'; if (how === 'free' && !this.now) { this.wish = 'O'; this.straight = true; } }  // 'free': macOS counts more room. 'less': it does not. 'stop': somebody stopped it
  // ---- where to, when bar b of a part is reached. null: straight on
  next_(seg, b) {
    const { work } = this, last = b * BAR >= LEN[seg], free = work === 'free', over = free || work === 'less';
    if (seg === 'O') return this.straight ? 'R' : this.calm;
    if (CALM.includes(seg)) {
      if (work === 'less') return 'E';
      if (last && work === 'erase' && this.peaks > 1 && this.rest > 30) return 'E';         // long work: two peaks were heard, now a minute of silence
      if (free || work === 'erase' && (!this.peaks || last || b >= 4 && this.rest <= 7)) return 'R';
      if (!last) return null;
      if (work === 'wait') return 'E';
      return this.other(seg);
    }
    if (seg === 'R') return !last ? null : free ? (this.peaks ? 'N' : 'S') : this.peak;
    if (PEAK.includes(seg)) {
      if (last) return free ? 'N' : work === 'less' ? 'E' : this.rest <= 5 ? this.other(seg) : this.calm;
      return over && b % 2 && b > 1 ? (free ? 'K' : 'E') : null;                             // four bars of it at least, so that nobody misses what the rise promised
    }
    if (seg === 'K') return free ? 'N' : this.peak;
    return last ? '' : null;                                                              // the light and the quiet end ring out by themselves
  }
  other(s) { return { C: 'V', V: 'C', P: 'G', G: 'P' }[s]; }
  /// `rest`: bars that are probably left, only used in long work. Returns what begins on this sixteenth: [slot, from step, strength].
  step(rest = 1e6) {
    this.rest = rest; const out = [], n = this.now;
    if (n) n.i++;
    if (this.wish) {
      const stop = this.work === 'stop'; if (!n || (stop ? n.i % 4 === 0 : true)) { if (n) out.push(['cut', n.seg, stop ? .3 : .15]); this.go(this.wish, out); this.wish = null; }
    } else if (n) {
      if (this.push && n.i % 4 === 0) { this.push = false; if (CALM.includes(n.seg) && n.i % BAR < 13 && n.i % BAR) out.push(['Z', 0]); }
      if (n.i % BAR === 0 || n.i >= LEN[n.seg]) {
        const b = Math.ceil(n.i / BAR), to = this.next_(n.seg, n.i / BAR);
        if (to !== null) { if (n.i < LEN[n.seg]) out.push(['cut', n.seg, 0], [n.seg + b, 0]); if (to) this.go(to, out); else this.now = null; }
      }
    } else if (this.work === 'erase' && this.hush-- <= 0 | rest <= 9) { this.wish = 'O'; this.straight = true; }
    return out;
  }
  go(seg, out) {
    if (PEAK.includes(seg)) { this.peaks++; this.peak = this.other(seg); } if (CALM.includes(seg)) this.calm = this.other(seg); if (seg === 'E') this.hush = 28 * BAR; if (seg !== 'O') this.straight = false;
    this.now = { seg, i: 0 }; out.push([seg, 0]);
  }
}
