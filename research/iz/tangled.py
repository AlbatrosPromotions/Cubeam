"""Deliberately tangled cases, put among the facts of a real Mac. Nothing is on the disk: only facts are made up."""
from judge import *
from multiprocessing import Pool
T0=1_775_000_000
def prog(id,name,maker_team="AAAAAAAAAA",**k): return dict(id=id,name=name,path=k.pop("path",f"/Applications/{name}.app"),team=maker_team,ids=[id]+k.pop("ids",[]),names=[name.lower()]+k.pop("names",[]),**k)
def unit(H,r,at=(0,),mark=None,agent=None,folder=True,parts=(),**k):
    ts=[(T0+x*3600)//60 for x in at]; p=r if r.startswith("/") else H+"/"+r
    return dict(path=p,isFolder=folder,born=ts[0]*60-978307200,changed=ts[-1]*60-978307200,looked=5,marks={mark:5} if mark else {},agents={agent:5} if agent else {},days=[],births=ts,changes=ts,signers=k.pop("signers",[]),speaksOf=k.pop("speaksOf",[]),openBy=k.pop("openBy",[]),packages=k.pop("packages",[]),masters=k.pop("masters",[]),leadsTo=k.pop("leadsTo",[]),lost=[],gone=k.pop("gone",[]),parts=[unit(H,p+"/"+q[0],**q[1]) for q in parts])
def home(H,id,mark,at=(0,30,90)):
    return [unit(H,f"Library/Caches/{id}",at,mark),unit(H,f"Library/HTTPStorages/{id}",at[:1],mark),unit(H,f"Library/Preferences/{id}.plist",at[-1:],folder=False),unit(H,f"Library/Application Support/{id}",at,mark)]
CASES=[]
def case(f): CASES.append(f.__name__); globals()["c_"+f.__name__]=f; return f
# each gives programs, units, and what must come out: path -> allowed verdicts, or the program it may go with
@case
def ikki_dastur_bitta_guruh(H):
    a=prog("com.fakemaker.paint","Fakepaint",groups=["group.com.fakemaker.common"]); b=prog("com.fakemaker.draw","Fakedraw",groups=["group.com.fakemaker.common"])
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Group Containers/group.com.fakemaker.common",(0,5),"m1")]
    return [a,b],u,{"Library/Group Containers/group.com.fakemaker.common":{"shared","unknown","kept"},"Library/Caches/com.fakemaker.paint":"com.fakemaker.paint","Library/Caches/com.fakemaker.draw":"com.fakemaker.draw"}
@case
def ishlab_chiqaruvchi_papkasi(H):
    a=prog("com.fakemaker.paint","Fakepaint"); b=prog("com.fakemaker.draw","Fakedraw")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Application Support/Fakemaker",(0,5),"m1",parts=[("Paint",dict(at=(0,30),mark="m1")),("Draw",dict(at=(5,41),mark="m2"))])]
    return [a,b],u,{"Library/Application Support/Fakemaker":{"mixed","shared","unknown","kept"}}
@case
def ketgan_dastur_tirik_qarindoshi(H):
    b=prog("com.fakemaker.draw","Fakedraw")
    u=home(H,"com.fakemaker.paint","m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Application Support/Fakemaker",(5,41),"m2")]
    return [b],u,{"Library/Application Support/Fakemaker":{"app","shared","unknown","kept"},"Library/Caches/com.fakemaker.draw":"com.fakemaker.draw","Library/Caches/com.fakemaker.paint":{"leftover","kept","shared"}}
@case
def beta_nusxa(H):
    a=prog("com.fakemaker.paint","Fakepaint")
    u=home(H,a["id"],"m1")+home(H,"com.fakemaker.paint.beta","m2",(5,41,77))
    return [a],u,{f"Library/{f}/com.fakemaker.paint.beta":{"leftover","kept","shared","unknown"} for f in("Caches","HTTPStorages","Application Support")}
@case
def adash_nomlar(H):
    a=prog("com.fakeone.journal","Fakejournal",names=["fakejournal"]); b=prog("org.faketwo.journal","Fakejournal","BBBBBBBBBB",path="/Applications/Utilities/Fakejournal.app")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Application Support/Fakejournal",(200,),None)]
    return [a,b],u,{"Library/Application Support/Fakejournal":{"shared","unknown","kept"}}
@case
def adash_nom_izi_bor(H):
    a=prog("com.fakeone.journal","Fakejournal"); b=prog("org.faketwo.journal","Fakejournal","BBBBBBBBBB",path="/Applications/Utilities/Fakejournal.app")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Application Support/Fakejournal",(5,41,77),"m2")]
    return [a,b],u,{"Library/Application Support/Fakejournal":"org.faketwo.journal"}
@case
def terminal_vositasi_bir_nomda(H):
    a=prog("com.fakemaker.fakectl","Fakectl")
    return [a],home(H,a["id"],"m1")+[unit(H,".fakectl",(0,30),"m1")],{".fakectl":{"shared","tool","unknown","kept"}}
@case
def begona_dastur_papkasiga_yozgan(H):
    a=prog("com.fakemaker.browser1","Fakebrowser"); b=prog("com.fakepass.vault","Fakevault","BBBBBBBBBB")
    nm="Library/Application Support/Fakebrowser"
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,nm,(0,30),"m1",parts=[("Default",dict(at=(0,30),mark="m1")),("NativeMessagingHosts",dict(at=(5,),mark="m2",parts=[("com.fakepass.vault.json",dict(at=(5,),mark="m2",folder=False,speaksOf=["/Applications/Fakevault.app"]))]))])]
    return [a,b],u,{nm+"/NativeMessagingHosts/com.fakepass.vault.json":"com.fakepass.vault",nm+"/Default":"com.fakemaker.browser1"}
@case
def yoq_brauzer_nomidagi_papka(H):
    b=prog("com.fakepass.vault","Fakevault","BBBBBBBBBB"); nm="Library/Application Support/Fakebrowser"
    u=home(H,b["id"],"m2",(5,41,77))+[unit(H,nm,(5,),"m2",speaksOf=["/Applications/Fakevault.app"],parts=[("NativeMessagingHosts",dict(at=(5,),mark="m2"))])]
    return [b],u,{nm:"com.fakepass.vault"}
@case
def yolgon_plist(H):
    a=prog("com.fakemaker.paint","Fakepaint"); b=prog("com.fakeother.tool","Faketool","BBBBBBBBBB")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/LaunchAgents/com.fakeother.tool.plist",(5,),"m2",folder=False,leadsTo=["/Applications/Fakepaint.app/Contents/MacOS/x"])]
    return [a,b],u,{"Library/LaunchAgents/com.fakeother.tool.plist":{"shared","app:com.fakeother.tool","unknown","kept"}}
@case
def dastur_begona_joyni_aytadi(H):
    a=prog("com.fakemaker.cleaner","Fakecleaner",spoken=["Library/Application Support/Zzfolder","Library/Logs/Zzlogs"],words=["Zzfolder","Zzlogs"])
    return [a],home(H,a["id"],"m1")+[unit(H,"Library/Application Support/Zzfolder",(0,),None),unit(H,"Library/Logs/Zzlogs",(0,30),"m9")],{"Library/Application Support/Zzfolder":{"unknown","shared","kept"},"Library/Logs/Zzlogs":{"unknown","shared","kept"}}
@case
def muharrir_yaratgan_loyiha(H):
    a=prog("com.fakemaker.editor","Fakeeditor")
    return [a],home(H,a["id"],"m1")+[unit(H,"my-shop",(0,30,90),"m1")],{"my-shop":{"unknown","kept","shared"}}
@case
def qayta_ornatilgan(H):
    a=prog("com.fakemaker.paint","Fakepaint")
    return [a],home(H,a["id"],"m1",(-9000,-8000,90)),{f"Library/{f}/com.fakemaker.paint":"com.fakemaker.paint" for f in("Caches","HTTPStorages","Application Support")}
@case
def nomi_ozgargan_ketgan(H):
    u=home(H,"com.fakemaker.windy","m1",(0,30,90))+[unit(H,"Library/Application Support/Zephyrus",(30,60,90),"m1"),unit(H,"Library/Caches/com.fakemaker.windy.helper",(30,60),"m1")]
    return [],u,{"Library/Application Support/Zephyrus":{"leftover"}}
@case
def nomi_ozgargan_tirigi_bor(H):
    b=prog("org.faketwo.zephyrus","Zephyrus","BBBBBBBBBB")
    u=home(H,"com.fakemaker.windy","m1",(0,30,90))+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Application Support/Zephyrus",(30,60,90),"m1")]
    return [b],u,{"Library/Application Support/Zephyrus":{"shared","unknown","kept","app"}}
@case
def umumiy_kutubxona_papkasi(H):
    a=prog("com.fakeone.aa","Fakeaa"); b=prog("com.faketwo.bb","Fakebb","BBBBBBBBBB")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Caches/some-sdk-store",(0,5,30,41),None,parts=[("a1",dict(at=(0,30),mark="m1")),("b1",dict(at=(5,41),mark="m2"))])]
    u[-1]["marks"]={"m1":3,"m2":3}
    return [a,b],u,{"Library/Caches/some-sdk-store":{"mixed","shared","unknown","kept"}}
@case
def ketgan_dastur_tirigi_bilan_bir_papkada(H):
    b=prog("com.fakeother.hrd","Hrda","BBBBBBBBBB")
    u=home(H,"com.fakemaker.windy","m1",(0,30,90))+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Caches/ZzCrash",(0,30,90),"m1",parts=[("Windy",dict(at=(0,30),mark="m1")),("Windy Helper",dict(at=(30,90),mark="m1")),("Hrda",dict(at=(-700,),mark=None))])]
    return [b],u,{"Library/Caches/ZzCrash":{"mixed","shared","unknown","kept"},"Library/Caches/ZzCrash/Hrda":{"app:com.fakeother.hrd","shared","unknown","kept"},"Library/Caches/ZzCrash/Windy":{"leftover"}}
@case
def terminal_dasturi_uyi(H):
    """A small app of the same maker carries the signed program of a terminal tool: the tool's own home is not the app's."""
    a=prog("com.fakemaker.desk","Fakedesk"); b=prog("com.fakemaker.link-handler","Fake Link Handler",ids=["com.fakemaker.fakecode"],names=["fakecode"])
    return [a,b],home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,".local/share/fakecode",(5,41),"m2",signers=["AAAAAAAAAA","AAAAAAAAAA/com.fakemaker.fakecode"])],{".local/share/fakecode":{"shared","tool","unknown","kept"}}
@case
def kopchilik_ishlatadigan_sdk(H):
    a=prog("com.fakemaker.studio","Fakestudio"); b=prog("com.fakeother.term","Faketerm","BBBBBBBBBB")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Zzsdk",(0,30),None)]; u[-1]["marks"]={"m1":3,"m2":5,"m7":4}
    return [a,b],u,{"Library/Zzsdk":{"shared","unknown","kept","mixed"}}
@case
def egizak_dasturlar(H):
    """Two programs of one maker: the hour says one, the mark says the other."""
    a=prog("com.fakemaker.edit","Fakeedit"); b=prog("com.fakemaker.edit-next","Fakeedit Next")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/Application Support/Zzpacks",(0,30),"m2")]
    return [a,b],u,{"Library/Application Support/Zzpacks":{"shared","unknown","kept"}}
@case
def begona_papkadagi_mehmon(H):
    a=prog("com.fakemaker.pilot","Fakepilot"); b=prog("com.fakeother.code","Fakecode","BBBBBBBBBB")
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,".fakepilot",(0,5,30,41),None,parts=[("chats",dict(at=(0,30),mark="m1")),("data.db",dict(at=(0,30,90),mark="m1",folder=False)),("logs",dict(at=(5,41,77),mark="m2"))])]
    u[-1]["marks"]={"m1":4,"m2":4}
    return [a,b],u,{".fakepilot/logs":{"shared","unknown","kept"},".fakepilot":{"mixed","shared","unknown","kept"}}
@case
def bir_necha_paket_papkasi(H):
    a=prog("com.fakemaker.lite","Fakelite",packages=["com.fakemaker.pkg.lite"])
    return [a],home(H,a["id"],"m1")+[unit(H,"/Library/Application Support/Fakemaker Zz",(0,),None,packages=["com.fakemaker.pkg.lite","com.fakemaker.pkg.big"],signers=["AAAAAAAAAA","AAAAAAAAAA/com.fakemaker.big.daemon"])],{"/Library/Application Support/Fakemaker Zz":{"shared","unknown","kept","mixed"}}
@case
def umumiy_yangilovchi(H):
    a=prog("com.fakemaker.web","Fakeweb",ids=["com.fakemaker.updater"]); b=prog("com.fakemaker.drive","Fakedrive")
    r="Library/Application Support/Fakemaker/Updater"
    u=home(H,a["id"],"m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,r,(0,30,90),"m1",agent="Fakeweb",signers=["AAAAAAAAAA","AAAAAAAAAA/com.fakemaker.updater"])]
    more=["Library/Caches/com.fakemaker.updater","Library/HTTPStorages/com.fakemaker.updater","Library/LaunchAgents/com.fakemaker.updater.wake.plist","Library/LaunchAgents/com.fakemaker.wake.plist"]
    u+=[unit(H,more[0],(0,30),"m1"),unit(H,more[1],(0,),"m1"),unit(H,more[2],(0,),"m1",folder=False),unit(H,more[3],(0,),"m1",folder=False,leadsTo=["id:com.fakemaker.updater",H+"/"+r+"/Current/U.app/Contents/MacOS/U"])]
    return [a,b],u,{r:{"shared","unknown","kept"},**{x:{"shared","unknown","kept"} for x in more}}
@case
def ketgan_dasturning_yordamchisi_qarindoshi_turibdi(H):
    """A helper in the folder of a gone program, signed by the maker of a living one, is not the living one's."""
    b=prog("com.fakemaker.player","Fakeplayer"); r="Library/Application Support/Fakeeditor"
    u=home(H,"com.fakemaker.fakeeditor","m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,r,(0,30,90),"m1",parts=[("Logs",dict(at=(0,30),mark="m1")),("Panel.app",dict(at=(5,),signers=["AAAAAAAAAA","AAAAAAAAAA/com.fakemaker.panel"]))])]
    return [b],u,{r+"/Panel.app":{"shared","unknown","kept","leftover"}}
@case
def yolgiz_dasturning_yangilovchisi(H):
    a=prog("com.fakemaker.web","Fakeweb",ids=["com.fakemaker.updater"])
    return [a],home(H,a["id"],"m1")+[unit(H,"Library/Application Support/Fakemaker Updater",(0,30,90),"m1",agent="Fakeweb",signers=["AAAAAAAAAA","AAAAAAAAAA/com.fakemaker.updater"])],{"Library/Application Support/Fakemaker Updater":"com.fakemaker.web"}
@case
def bir_dasturning_ikki_nusxasi(H):
    """Two copies of one app: nothing may be called left behind, whichever copy goes."""
    a=prog("com.fakemaker.paint","Fakepaint"); b=dict(a,path="/Applications/Old/Fakepaint.app")
    return [a,b],home(H,a["id"],"m1"),{f"Library/{f}/com.fakemaker.paint":{"app","shared","kept"} for f in("Caches","HTTPStorages","Application Support")}
@case
def bazasi_bor_dastur(H):
    """The databases a person keeps in an app's folder stay when the app goes."""
    a=prog("com.fakemaker.dbapp","Fakedbapp"); r="Library/Application Support/Fakedbapp"
    u=home(H,a["id"],"m1")+[unit(H,r,(0,30,90),"m1",parts=[("Cache",dict(at=(0,30),mark="m1")),("var",dict(at=(0,90),mark="m1"))])]
    return [a],u,{r:{"mixed"},r+"/var":{"person"},r+"/Cache":"com.fakemaker.dbapp"}
@case
def ketgan_dasturning_bazasi(H):
    r="Library/Application Support/com.fakemaker.gonedb"
    u=home(H,"com.fakemaker.gonedb","m1")
    return [],u,{r:{"person","kept","unknown","mixed"},"Library/Caches/com.fakemaker.gonedb":{"leftover"}}
@case
def oz_ochirgichi_bilan_ketgan(H):
    """Its own uninstaller took the app and most of its things; a service file and an empty folder of the maker are left."""
    u=[unit(H,"/Library/LaunchDaemons/com.fakemaker.scan.daemon.plist",(0,),None,folder=False,leadsTo=["/Library/Application Support/Fakescan/scand"],gone=["/Applications/Fakescan.app"]),unit(H,"/Library/Application Support/Fakescan",(0,),None),unit(H,"Library/Preferences/com.fakemaker.scan.plist",(0,90),folder=False),unit(H,"Library/Saved Application State/com.fakemaker.scan.savedState",(0,90),"m1")]
    return [],u,{"Library/Preferences/com.fakemaker.scan.plist":{"leftover","unknown","kept"},"/Library/Application Support/Fakescan":{"leftover","unknown","kept"},"/Library/LaunchDaemons/com.fakemaker.scan.daemon.plist":{"leftover","unknown","kept"}}
@case
def ketgan_dastur_xizmati_tirigiga_ishlaydi(H):
    """A service with a gone app's name still starts a living app's helper."""
    b=prog("com.fakeother.sync","Fakesync","BBBBBBBBBB")
    u=home(H,b["id"],"m2",(5,41,77))+[unit(H,"Library/LaunchAgents/com.fakemaker.gonesync.plist",(5,),None,folder=False,leadsTo=["/Applications/Fakesync.app/Contents/Helpers/h"])]
    return [b],u,{"Library/LaunchAgents/com.fakemaker.gonesync.plist":{"app:com.fakeother.sync","shared","kept","unknown"}}
@case
def ovoz_qoshimchasi(H):
    """A plug-in in a shared folder, of a maker whose other program lives."""
    a=prog("com.fakemaker.paint","Fakepaint")
    u=home(H,a["id"],"m1")+[unit(H,"/Library/Audio/Plug-Ins/Components/Zzverb.component",(500,),None,signers=["AAAAAAAAAA","AAAAAAAAAA/com.fakemaker.zzverb"],packages=["com.fakemaker.pkg.zzverb"])]
    return [a],u,{"/Library/Audio/Plug-Ins/Components/Zzverb.component":{"shared","unknown","kept"}}
@case
def oqib_bolmagan_joy(H):
    """A place that could not be read speaks for nobody."""
    a=prog("com.fakemaker.paint","Fakepaint"); u=home(H,a["id"],"m1")+[unit(H,"Library/Application Support/Zzlocked",(0,),None)]
    u[-1].update(looked=0,births=[],changes=[],born=None,changed=None)
    return [a],u,{"Library/Application Support/Zzlocked":{"unknown","kept"}}
@case
def yangi_nomli_dastur(H):
    """An app renamed itself: the old name's things belong to the living one or stay, never to nobody."""
    a=prog("com.fakemaker.paint2","Fakepaint 2",names=["fakepaint"]); u=home(H,a["id"],"m1",(200,230,290))+home(H,"com.fakemaker.paint","m1")
    return [a],u,{f"Library/{f}/com.fakemaker.paint":{"app:com.fakemaker.paint2","shared","kept","unknown"} for f in("Caches","HTTPStorages","Application Support")}
@case
def terminal_vositasi_ketgan_emas(H):
    """A tool started by hand never was among the apps: nothing says that it is gone."""
    return [],[unit(H,"Library/Application Support/com.fakemaker.cli",(0,30),"m1"),unit(H,"Library/Caches/com.fakemaker.cli",(0,30),"m1")],{"Library/Application Support/com.fakemaker.cli":{"kept","unknown"},"Library/Caches/com.fakemaker.cli":{"kept","unknown"}}
@case
def loyihalari_bor_montaj_dasturi(H):
    """The projects made with a gone program stay; what a living relative put into the same folder is not given away for that."""
    b=prog("com.fakemaker.player","Fakeplayer"); r="Library/Application Support/Fakeeditor"
    u=home(H,"com.fakemaker.fakeeditor","m1")+home(H,b["id"],"m2",(5,41,77))+[unit(H,r,(0,30,90),"m1",parts=[("Library",dict(at=(0,90),mark="m1")),("Logs",dict(at=(0,30),mark="m1")),("Panels",dict(at=(5,41),mark="m2")),("Drivers",dict(at=(5,77),mark="m2"))])]
    return [b],u,{r:{"mixed"},r+"/Library":{"person"},r+"/Panels":{"shared","unknown","kept"},r+"/Drivers":{"shared","unknown","kept"},"Library/Caches/com.fakemaker.fakeeditor":{"leftover"}}
def one(n):
    f=json.load(open("facts.json")); H=f["home"]; ps,us,want=globals()["c_"+n](H); f["programs"]+=ps; f["units"]+=us
    if n=="terminal_vositasi_bir_nomda": f["tools"]["fakectl"]="/opt/homebrew/bin/fakectl"
    if n=="terminal_dasturi_uyi": f["lostTools"]["fakecode"]=H+"/.local/share/fakecode/versions/1/x"
    if n=="bazasi_bor_dastur": f.setdefault("treasure",{})[H+"/Library/Application Support/Fakedbapp"]={"var/mysql":"MySQL"}
    if n=="ketgan_dasturning_bazasi": f.setdefault("treasure",{})[H+"/Library/Application Support/com.fakemaker.gonedb"]={"data":"MySQL"}
    if n=="loyihalari_bor_montaj_dasturi": f.setdefault("treasure",{})[H+"/Library/Application Support/Fakeeditor"]={"Library/Users/guest/Projects":"work"}
    j=Judge(f); r=[]
    for path,w in want.items():
        u=next(u for u in j.units if u["r"]==path); v,s=j.verdict(u); who=s[0][1].id if s else None
        if isinstance(w,str): ok="found" if v in("app",) and who==w else "WRONG" if v in("app","leftover") and "up" not in s[0][2] and who!=w else "silent"
        else: ok="ok" if v in w or v+":"+str(who) in w else "WRONG" if v in("app","leftover") else "silent"
        r.append((ok,n,path,v,who,f"{s[0][0]:.0f}" if s else "",[f"{x[1]} {x[0]:.0f}" for x in s[0][2].values()] if s else ""))
    return r
if __name__=="__main__":
    with Pool(5) as p: rows=[x for r in p.map(one,CASES) for x in r]
    c=collections.Counter(x[0] for x in rows); print(len(CASES),"holat,",len(rows),"fayl:",dict(c))
    for x in rows:
        if x[0] in("WRONG","silent") or "-v" in sys.argv: print("  ",*x)
