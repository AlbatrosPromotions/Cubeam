"""Every verdict in one line each, to lay beside the Swift one."""
from judge import *
import time
t=time.time(); j=Judge(json.load(open(sys.argv[1] if len(sys.argv)>1 else "facts.json")))
def go(u):
    v,s=j.verdict(u); print("\t".join([u["path"],v,s[0][1].id if s else "-",f"{s[0][0]:.1f}" if s else "-",",".join(sorted(s[0][2])) if s else "-"]))
    for c in u["parts"]: go(c)
for u in j.units:
    if u["depth"]==0: go(u)
for g in sorted(j.ghosts.values(),key=lambda g:g.id): print("\t".join(["GHOST",g.id,g.kind,g.into.id if g.into else "-",getattr(g,"shown",g.name)]))
print(round(time.time()-t,1),"s",file=sys.stderr)
