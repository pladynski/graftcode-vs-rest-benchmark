import json, sys, statistics as st, collections
run = sys.argv[1]
rows = [json.loads(l) for l in open(f"{run}/results.jsonl")]
S = ["java", "netcore", "python", "node", "php", "ruby"]; C = ["node", "netcore", "python"]
CN = {"node": "Node", "netcore": ".NET 8", "python": "Python"}
SN = {"java": "Java", "netcore": ".NET", "python": "Python", "node": "Node", "php": "PHP", "ruby": "Ruby"}
MN = {"gc-ws": "Graftcode WebSocket", "gc-h2": "Graftcode HTTP/2", "grpc": "gRPC (HTTP/2)", "grpcweb": "gRPC-Web (HTTP/1.1, Envoy)", "grpcws": "gRPC-Web over WebSocket (grpcwebproxy)"}
d = collections.defaultdict(list); err = {}
for r in rows:
    k = (r["caller"], r["server"], r["mode"])
    if "error" in r: err[k] = r["error"]
    else: d[k].append(r)
def agg(k):
    v = d.get(k)
    if not v: return None
    t = [x["totalMs"] for x in v]
    return dict(med=st.median(t), mn=min(t), mx=max(t), n=len(t), first=st.median([x["firstMs"] for x in v]), conns=sorted({x["conns"] for x in v}))
def cell(a): return f"{a['med']:.1f} [{a['mn']:.1f}-{a['mx']:.1f}]" if a else "n/a"
out = [f"# Graftcode vs gRPC: 1000 sequential calls, ms, median [min-max] of {max((len(v) for v in d.values()), default=0)} runs", ""]
groups = [("HTTP/1.1", ["gc-ws", "grpcweb"]), ("HTTP/2 (and WebSocket)", ["gc-h2", "gc-ws", "grpc", "grpcws"])]
for title, modes in groups:
    out += [f"## {title}", "", "| caller → server | " + " | ".join(MN[m] for m in modes) + " |", "|---" * (len(modes) + 1) + "|"]
    for c in C:
        for s in S:
            out.append(f"| {CN[c]} → {SN[s]} | " + " | ".join(cell(agg((c, s, m))) if (m != "grpcws" or c == "node") else "n/a (no client)" for m in modes) + " |")
    best = sorted((agg((c, s, m))["med"], c, s, m) for c in C for s in S for m in modes if agg((c, s, m)))
    if best: out += ["", f"Fastest in group: {CN[best[0][1]]} → {SN[best[0][2]]} via {MN[best[0][3]]}: {best[0][0]:.1f} ms"]
    for m in modes:
        bm = sorted((agg((c, s, m))["med"], c, s) for c in C for s in S if agg((c, s, m)))
        if bm: out.append(f"- fastest {MN[m]}: {CN[bm[0][1]]} → {SN[bm[0][2]]} {bm[0][0]:.1f} ms")
    out.append("")
allb = sorted((agg(k)["med"], k) for k in d)
out += [f"Fastest overall: {CN[allb[0][1][0]]} → {SN[allb[0][1][1]]} via {MN[allb[0][1][2]]}: {allb[0][0]:.1f} ms", ""]
out += ["## First call (ms, median) and connections to the target port at the end of the run", "", "| caller → server | " + " | ".join(MN[m] for m in MN) + " |", "|---" * (len(MN) + 1) + "|"]
for c in C:
    for s in S:
        out.append(f"| {CN[c]} → {SN[s]} | " + " | ".join((lambda a: f"{a['first']:.1f} / conns {','.join(map(str, a['conns']))}" if a else "-")(agg((c, s, m))) for m in MN) + " |")
if err:
    out += ["", "## Errors"] + [f"- {k}: {v[:200]}" for k, v in sorted(err.items())]
print("\n".join(out))
