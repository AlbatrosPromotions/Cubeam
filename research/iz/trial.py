"""Two ways of a trial, tried on made-up programs only: A) leave it in its place and watch whether it is read, B) take it away and watch whether it comes back."""
import os,sys,time,shutil,subprocess,sqlite3,ctypes,json
B=os.path.join(os.path.dirname(os.path.abspath(__file__)),"dunyo"); shutil.rmtree(B,ignore_errors=True); os.makedirs(B)
L=ctypes.CDLL(None,use_errno=True)
AS={ # what a program does with its place when it starts
"sozlamani oʻqiydi, boʻlmasa yangisini yozadi":"import json\ntry: json.load(open(P+'/config.json'))\nexcept OSError: os.makedirs(P,exist_ok=True); open(P+'/config.json','w').write('{}')",
"sozlamani oʻqiydi, boʻlmasa jim ishlayveradi":"try: open(P+'/config.json').read()\nexcept OSError: pass",
"sozlama boʻlmasa yiqiladi":"open(P+'/config.json').read()",
"papkani roʻyxat qiladi":"try: os.listdir(P)\nexcept OSError: pass",
"faqat bor-yoʻqligini tekshiradi":"os.path.exists(P+'/license')",
"bazani ochadi":"import sqlite3\nos.makedirs(P,exist_ok=True); c=sqlite3.connect(P+'/a.db'); c.execute('create table if not exists t(x)'); list(c.execute('select * from t')); c.close()",
"jurnalga qoʻshib yozadi":"os.makedirs(P,exist_ok=True); open(P+'/a.log','a').write('x')",
"kutubxonani yuklaydi":"import mmap\ntry:\n h=open(P+'/lib.bin','rb'); m=mmap.mmap(h.fileno(),0,access=mmap.ACCESS_READ); m[9]\nexcept OSError: pass",
"umuman tegmaydi (haqiqiy qoldiq)":"pass"}
def make(p):
    os.makedirs(p); open(p+"/config.json","w").write('{"a":1}'); open(p+"/license","w").write("k"); open(p+"/lib.bin","wb").write(b"\1"*9000); open(p+"/a.log","w").write("0")
    c=sqlite3.connect(p+"/a.db"); c.execute("create table t(x)"); c.commit(); c.close()
def everything(p): return [p]+[os.path.join(d,f) for d,ds,fs in os.walk(p) for f in ds+fs]
def trap(p):
    """Set the time of last reading to before the last change: macOS then writes down the next reading. The content and the time of change stay."""
    s={}
    for x in sorted(everything(p),key=len,reverse=True):
        st=os.lstat(x); os.utime(x,ns=(st.st_mtime_ns-10**12,st.st_mtime_ns),follow_symlinks=False); s[x]=(os.lstat(x).st_atime_ns,st.st_mtime_ns)
    return s
def sprung(p,s):
    r=[]
    for x in everything(p):
        st=os.lstat(x)
        if x not in s: r.append("yangi")
        elif st.st_mtime_ns!=s[x][1]: r.append("yozildi")
        elif st.st_atime_ns!=s[x][0]: r.append("oʻqildi")
    return sorted(set(r))
def quiet(): L.setiopolicy_np(2,0,1)
def start(code,p): return subprocess.run([sys.executable,"-c",f"import os,ctypes\nctypes.CDLL(None).setiopolicy_np(2,0,0)\nP={p!r}\n"+code],capture_output=True).returncode
quiet()
print(f"{'dastur':48} {'joyida kuzatish':26} olib qoʻyish")
for n,(name,code) in enumerate(AS.items()):
    p=f"{B}/a{n}"; make(p); time.sleep(.05); s=trap(p); c1=start(code,p); a=sprung(p,s)
    q=f"{B}/b{n}"; make(q); os.rename(q,f"{B}/chetda{n}"); c2=start(code,q); b=(["qayta yaratildi"] if os.path.exists(q) else [])+(["yiqildi"] if c2 else [])
    print(f"{name:48} {', '.join(a) or '—':26} {', '.join(b) or '—'}")
# bringing back never writes over anything
SWAP,EXCL=2,4
def move(a,b,f): return L.renamex_np(a.encode(),b.encode(),f)==0
p=f"{B}/q"; make(p); before={x.replace(p,''):(open(x,'rb').read() if os.path.isfile(x) else None) for x in everything(p)}
move(p,p+".chet",EXCL); print("boʻsh joyga qaytdi:",move(p+".chet",p,EXCL),"oʻzgarmadi:",before=={x.replace(p,''):(open(x,'rb').read() if os.path.isfile(x) else None) for x in everything(p)})
move(p,p+".chet",EXCL); os.makedirs(p); open(p+"/config.json","w").write("yangi")
print("band joyga qaytmadi:",not move(p+".chet",p,EXCL),"| almashtirildi:",move(p+".chet",p,SWAP),"| eskisi joyida:",open(p+"/config.json").read()=='{"a":1}',"| yangisi chetda butun:",open(p+".chet/config.json").read()=="yangi")
