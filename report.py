import json, sys, statistics as st, collections
run = sys.argv[1]
rows = [json.loads(l) for l in open(f"{run}/results.jsonl")]
S = ["java", "netcore", "python", "node", "php", "ruby"]; C = ["node", "netcore", "python"]
CN = {"node": "JavaScript (Node)", "netcore": ".NET 8", "python": "Python"}
d = collections.defaultdict(list); err = {}
for r in rows:
    k = (r["caller"], r["server"], r["mode"])
    if "error" in r: err[k] = r["error"]
    else: d[k].append(r)
def agg(k):
    v = d.get(k)
    if not v: return None
    t = [x["totalMs"] for x in v]
    return dict(med=st.median(t), mn=min(t), mx=max(t), n=len(t), first=st.median([x["firstMs"] for x in v]),
                conns=sorted({x["conns"] for x in v}), pids=sorted({str(x["pid"]) for x in v}), spid=sorted({x.get("serverPid","") for x in v}))
patched = {("python", "php", "graft")}
out = ["## 1000 sequential calls, median of runs [min-max] ms; per-call avg µs (median)", "",
       "| caller \u2192 server | Graftcode ms | Graftcode µs/call | REST ms | REST µs/call | REST/Graftcode | first call GC / REST ms | conns GC / REST |",
       "|---|---|---|---|---|---|---|---|"]
allv = []; allv2 = []
for c in C:
    for s in S:
        g, r = agg((c, s, "graft")), agg((c, s, "rest"))
        star = "*" if (c, s, "graft") in patched else ""
        gs = f"{g['med']:.1f} [{g['mn']:.1f}-{g['mx']:.1f}]{star}" if g else "N/A"
        gu = f"{g['med']:.0f}" if g else "N/A"
        rs = f"{r['med']:.1f} [{r['mn']:.1f}-{r['mx']:.1f}]" if r else "N/A"
        ru = f"{r['med']:.0f}" if r else "N/A"
        ratio = f"{r['med']/g['med']:.2f}x" if g and r else "-"
        first = f"{g['first']:.1f} / {r['first']:.1f}" if g and r else (f"- / {r['first']:.1f}" if r else "-")
        conns = f"{','.join(map(str,g['conns'])) if g else '-'} / {','.join(map(str,r['conns'])) if r else '-'}"
        out.append(f"| {CN[c]} \u2192 {s} | {gs} | {gu} | {rs} | {ru} | {ratio} | {first} | {conns} |")
        if g: allv.append((g["med"], c, s, "Graftcode" + star))
        if r: allv.append((r["med"], c, s, "REST"))
allv.sort()
out += ["", "## Lower-level REST client baseline (node:http Agent keepAlive maxSockets=1 / Python http.client one connection)", "",
        "| caller → server | Graftcode ms | REST raw-client ms | raw/Graftcode | conns |", "|---|---|---|---|---|"]
for c in ["node", "python"]:
    for s in S:
        g, h = agg((c, s, "graft")), agg((c, s, "resthttp"))
        if h: out.append(f"| {CN[c]} → {s} | {g['med']:.1f} | {h['med']:.1f} [{h['mn']:.1f}-{h['mx']:.1f}] | {h['med']/g['med']:.2f}x | {','.join(map(str,h['conns']))} |" if g else f"| {CN[c]} → {s} | N/A | {h['med']:.1f} | - | {','.join(map(str,h['conns']))} |")
        if h: allv2.append((h["med"], c, s, "REST raw client"))
out += ["", "* Python -> PHP: generated graft with its two parameters renamed to (a, b), see run-all.sh.", ""]
fg = min((x for x in allv if x[3].startswith("Graftcode")), default=None); fr = min((x for x in allv if x[3] == "REST"), default=None)
out.append(f"Fastest overall: {allv[0][1]} \u2192 {allv[0][2]} via {allv[0][3]}: {allv[0][0]:.1f} ms")
if fg: out.append(f"Fastest Graftcode: {fg[1]} \u2192 {fg[2]}: {fg[0]:.1f} ms")
if fr: out.append(f"Fastest REST: {fr[1]} \u2192 {fr[2]}: {fr[0]:.1f} ms")
if allv2:
    a2 = min(allv2); out.append(f"Fastest REST with raw client: {a2[1]} → {a2[2]}: {a2[0]:.1f} ms")
wins = sum(1 for c in C for s in S if agg((c,s,"graft")) and agg((c,s,"rest")) and agg((c,s,"graft"))["med"] < agg((c,s,"rest"))["med"])
both = sum(1 for c in C for s in S if agg((c,s,"graft")) and agg((c,s,"rest")))
out.append(f"Graftcode faster in {wins}/{both} pairs measured both ways")
if err:
    out += ["", "Errors / N/A:"] + [f"- {k[0]} \u2192 {k[1]} ({k[2]}): {v[:250]}" for k, v in sorted(err.items())]
out += ["", "Per-pair caller PIDs / server PID (graft):"]
for c in C:
    for s in S:
        g = agg((c, s, "graft"))
        if g: out.append(f"- {c}\u2192{s}: caller pids {' '.join(g['pids'])}; gg pid {' '.join(g['spid'])}")
print("\n".join(out))
