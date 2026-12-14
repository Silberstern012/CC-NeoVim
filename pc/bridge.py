# pc/bridge.py - Bridge: PC Neovim <-> CC Neovim + Git
# WebSocket :8765 for CC, HTTP :8766 for PC plugin + Git
import asyncio, json, os, subprocess, re, threading
from http.server import BaseHTTPRequestHandler, HTTPServer
try:
    import websockets
except ImportError:
    print("pip install websockets"); exit(1)

SYNC_DIR = os.path.abspath(os.environ.get("CC_NEOVIM_SYNC_DIR", "./sync"))
os.makedirs(SYNC_DIR, exist_ok=True)
clients = set()
loop = None

def safe_path(name):
    """Return a path inside SYNC_DIR, or None for an unsafe/invalid name."""
    if not isinstance(name, str) or not name or os.path.isabs(name):
        return None
    name = name.replace("\\", "/")
    if ".." in name.split("/"):
        return None
    path = os.path.abspath(os.path.join(SYNC_DIR, name))
    try:
        if os.path.commonpath((SYNC_DIR, path)) != SYNC_DIR:
            return None
    except ValueError:
        return None
    return path

def save_file(name, content):
    p=safe_path(name)
    if p is None or not isinstance(content, str):
        return False
    os.makedirs(os.path.dirname(p) or ".", exist_ok=True)
    with open(p, "w", encoding="utf-8") as handle:
        handle.write(content)
    print(f"[bridge] Saved {name} ({len(content)} chars)")
    return True

def run_git(args):
    try:
        r=subprocess.run(["git"]+args, cwd=SYNC_DIR, capture_output=True, text=True, timeout=30)
        return r.returncode==0, (r.stdout+r.stderr).strip()
    except Exception as e:
        return False, str(e)

async def broadcast(msg, sender=None):
    dead=set()
    for ws in clients:
        if ws==sender: continue
        try: await ws.send(msg)
        except: dead.add(ws)
    clients.difference_update(dead)

async def ws_handler(ws):
    clients.add(ws); print(f"[bridge] Client connected, total: {len(clients)}")
    try:
        async for raw in ws:
            try: data=json.loads(raw)
            except: continue
            if data.get("type")=="update":
                if save_file(data.get("file","untitled.lua"), data.get("content","")):
                    await broadcast(raw, sender=ws)
    finally:
        clients.discard(ws)

class HTTPHandler(BaseHTTPRequestHandler):
    def do_POST(self):
        length=int(self.headers.get('Content-Length',0)); body=self.rfile.read(length)
        try: data=json.loads(body) if body else {}
        except: data={}
        response={"success":False,"output":"unknown"}
        if self.path in ("/","/push"):
            ok=save_file(data.get("file","untitled.lua"), data.get("content",""))
            if ok and loop is not None:
                asyncio.run_coroutine_threadsafe(broadcast(json.dumps(data)), loop)
            response={"success":ok,"output":"" if ok else "invalid file name or content"}
        elif self.path=="/git/status":
            ok,out=run_git(["status","--porcelain","-b"]); branch="?"; ahead=0; behind=0; staged=[]; modified=[]; untracked=[]
            for line in out.splitlines():
                if line.startswith("##"):
                    branch=line[3:].split("...")[0].strip()
                    m=re.search(r"ahead (\d+)",line);  ahead=int(m.group(1)) if m else 0
                    m=re.search(r"behind (\d+)",line); behind=int(m.group(1)) if m else 0
                elif line.startswith("??"): untracked.append(line[3:].strip())
                elif len(line)>=3:
                    if line[1]=="M": modified.append(line[3:].strip())
                    if line[0] in "AMR": staged.append(line[3:].strip())
            response={"success":ok,"branch":branch,"ahead":ahead,"behind":behind,"staged":staged,"modified":modified,"untracked":untracked,"output":out}
        elif self.path=="/git/diff":
            fname=data.get("file"); args=["diff"]+ (["--",fname] if fname and fname!="." else [])
            ok,out=run_git(args); response={"success":ok,"output":out}
        elif self.path=="/git/add":
            fname=data.get("file","."); ok,out=run_git(["add","."] if fname=="." else ["add","--",fname]); response={"success":ok,"output":out}
        elif self.path=="/git/commit":
            ok,out=run_git(["commit","-m",data.get("message","Update from CC")]); response={"success":ok,"output":out}
        elif self.path=="/git/push": ok,out=run_git(["push"]); response={"success":ok,"output":out}
        elif self.path=="/git/pull": ok,out=run_git(["pull"]); response={"success":ok,"output":out}
        elif self.path=="/git/log":
            ok,out=run_git(["log",f"-{data.get('n',10)}","--pretty=format:%H|%an|%ad|%s","--date=short"]); commits=[]
            for line in out.splitlines():
                p=line.split("|",3)
                if len(p)==4: commits.append({"hash":p[0],"author":p[1],"date":p[2],"message":p[3]})
            response={"success":ok,"commits":commits,"output":out}
        elif self.path=="/git/branch":
            ok,out=run_git(["branch"]); branches=[]
            for line in out.splitlines():
                line=line.strip()
                if line: branches.append({"name":line[2:].strip() if line.startswith("*") else line,"current":line.startswith("*")})
            response={"success":ok,"branches":branches}
        elif self.path=="/git/checkout": ok,out=run_git(["checkout",data.get("branch","")]); response={"success":ok,"output":out}
        elif self.path=="/git/init": ok,out=run_git(["init"]); response={"success":ok,"output":out}
        else: response={"success":False,"output":f"Unknown {self.path}"}
        self.send_response(200); self.send_header("Content-Type","application/json"); self.end_headers()
        self.wfile.write(json.dumps(response).encode())
    def log_message(self,*a): pass

def run_http(): HTTPServer(("0.0.0.0",8766),HTTPHandler).serve_forever()
async def main():
    global loop; loop=asyncio.get_running_loop()
    threading.Thread(target=run_http,daemon=True).start()
    print("Bridge running: ws://0.0.0.0:8765  http://0.0.0.0:8766  dir:",os.path.abspath(SYNC_DIR))
    async with websockets.serve(ws_handler,"0.0.0.0",8765): await asyncio.Future()
asyncio.run(main())
