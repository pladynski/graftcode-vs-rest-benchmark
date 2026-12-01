# Usage: python bench.py graft <server> <wsUrl>  |  python bench.py rest <server> <baseUrl>
import importlib, json, os, subprocess, sys, time
from urllib.parse import urlparse

mode, server, url = sys.argv[1:4]
N, WARM = int(os.environ.get("N", 1000)), int(os.environ.get("WARM", 50))
GRAFTS = {  # server -> (graft package, module holding Calc)
    "java": ("graft_maven_bench_benchjava", "graft_maven_bench_benchjava.bench.calc"),
    "netcore": ("graft_nuget_benchnet", "graft_nuget_benchnet.bench_net.calc"),
    "python": ("graft_pypi_benchpy", "graft_pypi_benchpy.benchpy.calc"),
    "node": ("graft_npm_benchnode", "graft_npm_benchnode.calc"),
    "php": ("graft_packagist_bench_benchphp", "graft_packagist_bench_benchphp.bench.calc"),
    "ruby": ("graft_rubygems_calc", "graft_rubygems_calc.calc"),
}
if mode == "graft":
    pkg, calc_mod = GRAFTS[server]
    if os.environ.get("GRAFT_PKG"):
        pkg, calc_mod = os.environ["GRAFT_PKG"], os.environ["GRAFT_CALC"]
    cfg = importlib.import_module(pkg).GraftConfig
    cfg.host = url          # one graft client per process, reused for all calls
    cfg.stateless = True
    Calc = importlib.import_module(calc_mod).Calc
    call = lambda a, b: Calc.add(a, b)
elif mode == "resthttp":
    # stdlib http.client, one persistent HTTP/1.1 connection (lower-level REST baseline)
    import http.client
    u = urlparse(url); conn = http.client.HTTPConnection(u.hostname, u.port)
    def call(a, b):
        conn.request("POST", "/add", body=json.dumps({"a": a, "b": b}), headers={"Content-Type": "application/json"})
        return json.loads(conn.getresponse().read())["result"]
else:
    import requests
    s = requests.Session()  # keep-alive connection pool
    endpoint = url + "/add"
    call = lambda a, b: s.post(endpoint, json={"a": a, "b": b}).json()["result"]
port = urlparse(url).port

t = time.perf_counter_ns()
v = call(1, 2)
first_ms = (time.perf_counter_ns() - t) / 1e6
assert int(v) == 3, v
for i in range(WARM):
    call(i, 1)
t = time.perf_counter_ns()
for i in range(N):
    v = call(i, 1)
    if int(v) != i + 1:
        raise SystemExit(f"bad result {v} for {i}")
total_ms = (time.perf_counter_ns() - t) / 1e6
try:
    out = subprocess.run(["ss", "-tnpH", "state", "established", "dst", f":{port}"], capture_output=True, text=True).stdout
    conns = sum(1 for l in out.splitlines() if f"pid={os.getpid()}," in l)
except Exception:
    conns = -1
print(json.dumps({"caller": "python", "server": server, "mode": mode, "pid": os.getpid(), "n": N,
                  "firstMs": round(first_ms, 3), "totalMs": round(total_ms, 3), "avgUs": round(total_ms * 1000 / N, 1), "conns": conns}), flush=True)
os._exit(0)
