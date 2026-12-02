# Usage: python bench.py <mode> <server> <target>
#   graft   : Graftcode graft client; target ws://host:port/ws (WebSocket) or http://host:port/h2 (HTTP/2)
#   grpc    : native gRPC over HTTP/2 (grpcio), target host:port
#   grpcweb : gRPC-Web over HTTP/1.1 (sonora client, urllib3 keep-alive pool), target http://host:port
# One client/channel per process, reused for all calls.
import importlib, json, os, subprocess, sys, time
from urllib.parse import urlparse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
mode, server, target = sys.argv[1:4]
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
    cfg = importlib.import_module(pkg).GraftConfig
    cfg.host = target
    cfg.stateless = True
    Calc = importlib.import_module(calc_mod).Calc
    call = lambda a, b: Calc.add(a, b)
    port = urlparse(target).port
elif mode in ("grpc", "grpcweb"):
    import bench_pb2, bench_pb2_grpc
    if mode == "grpc":
        import grpc
        channel = grpc.insecure_channel(target)
        port = int(target.rsplit(":", 1)[1])
    else:
        import sonora.client
        channel = sonora.client.insecure_web_channel(target)
        port = urlparse(target).port
    if mode == "grpc":
        stub = bench_pb2_grpc.CalcStub(channel)
        add = stub.Add
    else:  # sonora's channel does not accept the newer generated-stub kwarg (_registered_method), so build the callable directly
        add = channel.unary_unary("/bench.Calc/Add", request_serializer=bench_pb2.AddRequest.SerializeToString,
                                  response_deserializer=bench_pb2.AddReply.FromString)
    call = lambda a, b: add(bench_pb2.AddRequest(a=a, b=b)).result
else:
    raise SystemExit("unknown mode " + mode)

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
