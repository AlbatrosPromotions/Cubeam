# plays a list of events, as in golden.json, from the sound file: every slot with the 12 ms before it, the fall at a cut and the fade. Olimjon heard the clean-ups of the page made by this.
import json, sys, numpy as np, soundfile as sf, subprocess
SR = 48000
S16 = 6400
def load(p):
    if p.endswith('.wav'): return sf.read(p, dtype='float32')[0].T
    return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-f', 'f32le', '-ac', '2', '-'], capture_output=True).stdout, np.float32).reshape(-1, 2).T
def render(X, slots, ev, secs):
    Y = np.zeros((2, int(secs * SR) + 48000)); live = []
    for at, what, x, *g in ev:
        t = at * S16
        if what == 'cut':
            v = [v for v in live if v['k'] == x][-1]; v['z'] = t; v['f'] = g[0] if g else 0
            continue
        live.append(dict(k=what, a=t, z=None, f=0))
    for v in live:
        s, n = slots[v['k']]; y = X[:, s * S16 - 576:(s + n) * S16].astype(float).copy()
        if v['z'] is not None:
            m = 576 + v['z'] - v['a']; f = int(v['f'] * SR)
            if f: y = y[:, :m + f]; y[:, m:] *= np.linspace(1, 0, y.shape[1] - m) ** 1.5
            else: y = y[:, :m]; y[:, max(0, m - 576):] *= np.linspace(1, 0, min(m, 576), endpoint=False)    # its ring has the same 12 ms, rising: together they are the part itself
        a = v['a'] - 576; y = y[:, max(0, -a):]; a = max(0, a); m = min(y.shape[1], Y.shape[1] - a)
        if m > 0: Y[:, a:a + m] += y[:, :m]
    return Y
if __name__ == '__main__':   # python3 mix.py 0 -> case 0 of golden.json as case-0.wav
    c = json.load(open('golden.json'))[int(sys.argv[1])]; X = load('../Resources/Music/Cubeam-asar.m4a'); sf.write(f'case-{sys.argv[1]}.wav', render(X, json.load(open('slots.json')), c['events'], c['sleeps'] / 7.5 + 7).T, SR)
