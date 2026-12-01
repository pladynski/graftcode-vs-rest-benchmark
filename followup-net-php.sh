#!/bin/bash
# Follow-up: .NET -> PHP over Graftcode via the phpv module BenchV\Calc::add(array $ab) (servers/phpv, gg port 47107). Same session: .NET -> PHP REST,
# plus Node -> PHP with both shapes (scalar vs array) to show the shape's own cost.
# Assumes gg php (47105), gg phpv (47107) and REST php (47305) are running and grafts installed: run `KEEP=1 ./run-all.sh` first.
B=$(cd "$(dirname "$0")" && pwd); RUN=$B/logs/followup-net-php-$(date +%Y%m%d-%H%M%S); mkdir -p $RUN
export N=1000 WARM=50 DOTNET_ROOT=$HOME/.dotnet; NC=$B/callers/netcore
pids_on() { ss -ltnpH "sport = :$1" | grep -oP 'pid=\K[0-9]+' | sort -u | xargs; }
rec() { local label=$1 port=$2; shift 2; out=$("$@" 2>>$RUN/stderr.log | grep -a '^{' | tail -1)
  [ -n "$out" ] && echo "$out" | sed "s/}\$/,\"label\":\"$label\",\"rep\":$r,\"serverPid\":\"$(pids_on $port)\"}/" >> $RUN/results.jsonl || echo "{\"label\":\"$label\",\"rep\":$r,\"error\":1}" >> $RUN/results.jsonl; echo "$label: $out"; }
for r in 1 2 3 4 5; do
  rec netcore-graft-php-array 47107 dotnet $NC/bin/Release/net8.0/Bench.dll graft php ws://localhost:47107/ws
  rec netcore-rest-php        47305 dotnet $NC/bin/Release/net8.0/Bench.dll rest php http://127.0.0.1:47305
  rec node-graft-php-scalar   47105 node $B/callers/node/bench.mjs graft php $(ls -d $B/callers/node/g-php/node_modules/@graft/*) ws://localhost:47105/ws
  rec node-graft-php-array    47107 env GRAFT_ARRAY=1 node $B/callers/node/bench.mjs graft php $(ls -d $B/callers/node/g-phpv/node_modules/@graft/*) ws://localhost:47107/ws
  rec node-rest-php           47305 node $B/callers/node/bench.mjs rest php http://127.0.0.1:47305
done
python3 - $RUN <<'PY' | tee $RUN/report.md
import json,sys,statistics as st,collections
d=collections.defaultdict(list)
for l in open(sys.argv[1]+"/results.jsonl"):
    r=json.loads(l)
    if "error" not in r: d[r["label"]].append(r)
for k,v in d.items():
    t=[x["totalMs"] for x in v]
    print(f"{k}: median {st.median(t):.1f} ms [{min(t):.1f}-{max(t):.1f}] n={len(t)} avg {st.median(t):.0f} µs/call, first call {st.median([x['firstMs'] for x in v]):.1f} ms, conns {sorted({x['conns'] for x in v})}, caller pids {[x['pid'] for x in v]}, server pid {sorted({x['serverPid'] for x in v})}")
PY
echo "date $(date -u '+%F %T UTC') loadavg $(cat /proc/loadavg)" >> $RUN/report.md
