#!/bin/bash
# Graftcode vs gRPC benchmark: callers {node, netcore, python} x servers {java, netcore, python, node, php, ruby}
# 1 timed first call, 50 warm-up calls, 1000 sequential timed add(a,b) calls per run; REPS interleaved runs, fresh caller process per run.
# Transports:
#   gc-ws   Graftcode over WebSocket (HTTP/1.1 upgrade)          caller -> gg :4710x/ws
#   gc-h2   Graftcode over HTTP/2 (h2c, gg --http2Server)        caller -> gg :4740x/h2
#   grpc    native gRPC over HTTP/2 (h2c)                        caller -> gRPC server :4750x
#   grpcweb gRPC-Web over HTTP/1.1                               caller -> Envoy (grpc_web filter) :4760x -> gRPC server
#   grpcws  gRPC-Web over WebSocket (Node caller only)           caller -> improbable grpcwebproxy --use_websockets :4770x -> gRPC server
set -u
G=$(cd "$(dirname "$0")" && pwd); B=$(dirname $G); T=$G/tools-bin; L=$G/logs; mkdir -p $L
RUN=$L/run-$(date +%Y%m%d-%H%M%S); mkdir -p $RUN
REPS=${REPS:-5}; export N=${N:-1000} WARM=${WARM:-50}
export DOTNET_ROOT=$HOME/.dotnet DOTNET_CLI_TELEMETRY_OPTOUT=1 PYTHONUNBUFFERED=1 PATH=$HOME/.dotnet:$PATH
export JAVA_HOME=$(dirname $(dirname $(readlink -f $(which java))))
SERVERS="java netcore python node php ruby"; CALLERS="node netcore python"
declare -A IDX=([java]=1 [netcore]=2 [python]=3 [node]=4 [php]=5 [ruby]=6 [phpv]=7)
pids_on() { ss -ltnpH "sport = :$1" | grep -oP 'pid=\K[0-9]+' | sort -u | xargs; }
log() { echo "[$(date '+%F %T %Z')] $*" | tee -a $RUN/runner.log; }
ALLPORTS() { for i in 1 2 3 4 5 6 7; do echo 4710$i 4740$i 4750$i 4760$i 4770$i; done; }
stop_all() { for p in $(ALLPORTS); do for pid in $(pids_on $p); do kill $pid 2>/dev/null; done; done; sleep 10
  # gg started with --http2Server did not always exit on SIGTERM in our runs (HTTP/2 listener stayed open): force-stop leftovers
  pgrep -f 'gg --runtime .*--gatewayName bench-' | xargs -r kill -9 2>/dev/null; sleep 1; }

# ---------- 0. tools + build ----------
log "tools + build"
mkdir -p $T; cd $T
[ -x $T/envoy ] || { curl -sSL -o envoy https://github.com/envoyproxy/envoy/releases/download/v1.40.2/envoy-1.40.2-linux-x86_64 && chmod +x envoy; }
[ -x $T/dist/grpcwebproxy-v0.15.0-linux-x86_64 ] || { curl -sSL -o gwp.zip https://github.com/improbable-eng/grpc-web/releases/download/v0.15.0/grpcwebproxy-v0.15.0-linux-x86_64.zip && unzip -oq gwp.zip; }
[ -x $T/roadrunner-3.3.1-linux-amd64/rr ] || { curl -sSL https://github.com/roadrunner-server/roadrunner/releases/download/v3.3.1/roadrunner-3.3.1-linux-amd64.tar.gz | tar xz; }
[ -x $T/protoc-gen-php-grpc-3.3.1-linux-amd64/protoc-gen-php-grpc ] || { curl -sSL https://github.com/roadrunner-server/roadrunner/releases/download/v3.3.1/protoc-gen-php-grpc-3.3.1-linux-amd64.tar.gz | tar xz; }
[ -x $T/protoc/bin/protoc ] || { curl -sSL -o protoc.zip https://github.com/protocolbuffers/protobuf/releases/download/v36.2/protoc-36.2-linux-x86_64.zip && unzip -oq protoc.zip -d protoc; }
PROTOC=$T/protoc/bin/protoc
(cd $B/servers/java && mvn -q package -DskipTests) && (cd $B/servers/netcore && dotnet build -c Release -v q > /dev/null)
(cd $G/servers/java && mvn -q package -DskipTests) && (cd $G/servers/netcore && dotnet build -c Release -v q > /dev/null)
(cd $G/servers/node && npm install --no-audit --no-fund > /dev/null 2>&1)
(cd $G/servers/python && { [ -x venv/bin/python ] || { python3 -m venv venv && venv/bin/pip install -q grpcio grpcio-tools; }; } && venv/bin/python -m grpc_tools.protoc -I../../proto --python_out=. --grpc_python_out=. ../../proto/bench.proto)
(cd $G/servers/ruby && grpc_tools_ruby_protoc -I../../proto --ruby_out=. --grpc_out=. ../../proto/bench.proto)
(cd $G/servers/php && mkdir -p gen && $PROTOC -I../../proto --php_out=gen --php-grpc_out=gen --plugin=protoc-gen-php-grpc=$T/protoc-gen-php-grpc-3.3.1-linux-amd64/protoc-gen-php-grpc ../../proto/bench.proto && COMPOSER_NO_INTERACTION=1 composer install -q)
(cd $G/callers/node && npm install --no-audit --no-fund > /dev/null 2>&1 && mkdir -p gen && $PROTOC -I../../proto --plugin=protoc-gen-es=node_modules/.bin/protoc-gen-es --es_out=gen --es_opt=target=js ../../proto/bench.proto)
(cd $G/callers/python && { [ -x venv/bin/python ] || { python3 -m venv venv && venv/bin/pip install -q grpcio grpcio-tools sonora; }; } && venv/bin/python -m grpc_tools.protoc -I../../proto --python_out=. --grpc_python_out=. ../../proto/bench.proto)
stop_all

# ---------- 1. gg servers: WebSocket :4710x and HTTP/2 :4740x (each gg in its own cwd) ----------
gg_start() { local s=$1 rt=$2 mod=$3 i=${IDX[$1]}; (cd $B/servers/$s && setsid gg --runtime $rt --modules $mod --port 4710$i --httpPort 4720$i --http2Server --http2Port 4740$i --gatewayName bench-$s > $L/gg-$s.log 2>&1 < /dev/null &); }
gg_start java    java    $B/servers/java/target/benchjava-1.0.0.jar
gg_start netcore netcore $B/servers/netcore/bin/Release/net8.0/BenchNet.dll
gg_start python  python  $B/servers/python
gg_start node    nodejs  $B/servers/node
HYPERTUBE_PHP_RUNTIME_PATH=/opt/php-zts-8.5/lib/libphp.so gg_start php php $B/servers/php/module
HYPERTUBE_PHP_RUNTIME_PATH=/opt/php-zts-8.5/lib/libphp.so gg_start phpv php $B/servers/phpv/module
gg_start ruby    ruby    $B/servers/ruby/calc.rb
for s in $SERVERS phpv; do i=${IDX[$s]}; for k in $(seq 120); do curl -sf -m 2 http://localhost:4710$i/npm > /dev/null && break; sleep 1; done
  log "gg $s pid=$(pids_on 4710$i) ws=:4710$i h2=:4740$i ($(pids_on 4740$i))"; done

# ---------- 2. install grafts (install commands from each gg's /npm /pypi /nuget endpoints) ----------
log "install grafts"
for s in $SERVERS phpv; do i=${IDX[$s]}
  cmd=$(curl -s http://localhost:4710$i/npm); reg=$(echo $cmd | grep -oP -- '--registry \K\S+'); pkg=$(echo $cmd | awk '{print $NF}')
  d=$G/callers/node/g-$s; rm -rf $d; mkdir -p $d; echo "{\"name\":\"c-$s\",\"private\":true}" > $d/package.json
  (cd $d && npm install --no-audit --no-fund --@graft:registry=$reg $pkg >> $RUN/install.log 2>&1) || log "npm graft for $s FAILED"
  [ $s = phpv ] && continue
  cmd=$(curl -s http://localhost:4710$i/pypi | sed "s#^pip#$G/callers/python/venv/bin/pip#")
  eval "$cmd -q --force-reinstall --no-deps --no-cache-dir" >> $RUN/install.log 2>&1 || log "pip graft for $s FAILED"
done
$G/callers/python/venv/bin/pip install -q hypertube-python-sdk >> $RUN/install.log 2>&1
# Python graft of the PHP module: generated add() has both parameters named unnamed_var; rename them to (a, b) so it imports.
PC=$(ls $G/callers/python/venv/lib/python3*/site-packages/graft_packagist_bench_benchphp/bench/calc.py 2>/dev/null | head -1)
if grep -q 'unnamed_var: int, unnamed_var: int' $PC 2>/dev/null; then
  sed -i 's/def add(unnamed_var: int, unnamed_var: int)/def add(a: int, b: int)/; s/invoke_static_method("add", unnamed_var, unnamed_var)/invoke_static_method("add", a, b)/' $PC; log "python graft for php: parameters renamed to (a, b)"; fi
NC=$G/callers/netcore; { echo '<?xml version="1.0" encoding="utf-8"?><configuration><packageSources><clear/><add key="nuget.org" value="https://api.nuget.org/v3/index.json"/>'
  for s in java netcore python node ruby phpv; do echo "<add key=\"graft-$s\" value=\"$(curl -s http://localhost:4710${IDX[$s]}/nuget | grep -oP -- '--source \K\S+')\"/>"; done
  echo '</packageSources><packageSourceMapping><packageSource key="nuget.org"><package pattern="*"/></packageSource>'
  for s in java netcore python node ruby phpv; do echo "<packageSource key=\"graft-$s\"><package pattern=\"$(curl -s http://localhost:4710${IDX[$s]}/nuget | awk '{print $4}')\"/></packageSource>"; done
  echo '</packageSourceMapping></configuration>'; } > $NC/nuget.config
rm -rf $NC/packages $NC/obj $NC/bin; (cd $NC && dotnet build -c Release -p:RestorePackagesPath=$NC/packages >> $RUN/install.log 2>&1) || log ".NET caller build FAILED"

# ---------- 3. gRPC servers :4750x, Envoy gRPC-Web :4760x, grpcwebproxy WebSocket :4770x ----------
log "start gRPC servers + proxies"
cd $G/servers/java    && setsid java -jar target/grpc-server-java-1.0.0.jar 47501             > $L/grpc-java.log 2>&1 < /dev/null &
cd $G/servers/netcore && setsid dotnet bin/Release/net8.0/GrpcServerNet.dll 47502            > $L/grpc-netcore.log 2>&1 < /dev/null &
cd $G/servers/python  && setsid venv/bin/python server.py 47503                              > $L/grpc-python.log 2>&1 < /dev/null &
cd $G/servers/node    && setsid node server.js 47504                                         > $L/grpc-node.log 2>&1 < /dev/null &
cd $G/servers/php     && setsid $T/roadrunner-3.3.1-linux-amd64/rr serve -c rr.yaml -o grpc.listen=tcp://127.0.0.1:47505 > $L/grpc-php.log 2>&1 < /dev/null &
cd $G/servers/ruby    && setsid ruby server.rb 47506                                         > $L/grpc-ruby.log 2>&1 < /dev/null &
$G/envoy/gen-envoy.sh > $RUN/envoy.yaml
cd $G && setsid $T/envoy -c $RUN/envoy.yaml --concurrency 1 -l warn --base-id 4711 > $L/envoy.log 2>&1 < /dev/null &
for i in 1 2 3 4 5 6; do setsid $T/dist/grpcwebproxy-v0.15.0-linux-x86_64 --backend_addr=127.0.0.1:4750$i --run_tls_server=false --server_http_debug_port=4770$i \
  --server_bind_address=127.0.0.1 --use_websockets --allow_all_origins > $L/grpcwebproxy-$i.log 2>&1 < /dev/null & done
cd $G; sleep 8
for i in 1 2 3 4 5 6; do log "server $i: grpc :4750$i pid=$(pids_on 4750$i)  envoy :4760$i pid=$(pids_on 4760$i)  grpcwebproxy :4770$i pid=$(pids_on 4770$i)"; done

# ---------- 4. versions ----------
{ echo "date: $(date '+%F %T %Z')"; echo "cpu: $(lscpu | grep 'Model name' | sed 's/.*: *//'), $(nproc) vCPU"; echo "kernel: $(uname -r)"; echo "loadavg before: $(cat /proc/loadavg)"
  echo "gg: $(sed 's/\x1b\[[0-9;]*m//g' $L/gg-java.log | grep -aoP 'Gateway \K[0-9.]+' | head -1)"
  echo "node: $(node -v)  hypertube-nodejs-sdk: $(node -p "require('$G/callers/node/g-java/node_modules/hypertube-nodejs-sdk/package.json').version")"
  echo "node caller libs: $(cd $G/callers/node && npm ls --depth=0 2>/dev/null | grep -oE '@[a-z-]+/[a-z-]+@[0-9.]+' | xargs)"
  echo "node server libs: $(cd $G/servers/node && npm ls --depth=0 2>/dev/null | grep -oE '@[a-z-]+/[a-z-]+@[0-9.]+' | xargs)"
  echo "dotnet: $(dotnet --list-runtimes | grep -E 'NETCore.App 8' | awk '{print $2}' | xargs)  caller pkgs: $(ls $NC/packages | grep -iE '^(grpc|google.protobuf|hypertube)' | while read p; do echo "$p/$(ls $NC/packages/$p)"; done | xargs)"
  echo "dotnet server: $(grep -oE '"Grpc\.AspNetCore/[0-9.]+"' $G/servers/netcore/obj/project.assets.json | head -1)"
  echo "python: $($G/callers/python/venv/bin/python -V)  caller: $($G/callers/python/venv/bin/pip list 2>/dev/null | grep -iE '^(grpcio|sonora|protobuf|hypertube-python-sdk|urllib3|h2) ' | xargs)"
  echo "python server: $($G/servers/python/venv/bin/pip list 2>/dev/null | grep -iE '^(grpcio|protobuf) ' | xargs)"
  echo "java: $(java -version 2>&1 | head -1)  grpc-java: $(grep -oP '<grpc.version>\K[^<]+' $G/servers/java/pom.xml)"
  echo "php: gg $(/opt/php-zts-8.5/bin/php -v | head -1 | cut -d' ' -f1-2) ZTS; gRPC server $(php -v | head -1 | cut -d' ' -f1-2) on $($T/roadrunner-3.3.1-linux-amd64/rr --version | cut -d' ' -f1-3), $(cd $G/servers/php && composer show 2>/dev/null | grep -E '^(spiral/roadrunner-grpc|google/protobuf) ' | awk '{print $1"@"$2}' | xargs)"
  echo "ruby: $(ruby -v | cut -d' ' -f1-2)  grpc gem: $(ruby -e 'require "grpc"; print GRPC::VERSION')"
  echo "envoy: $($T/envoy --version | grep -oP 'version: \S+' | cut -d/ -f2)  grpcwebproxy: v0.15.0 (improbable-eng)  protoc: $($PROTOC --version)"
} > $RUN/versions.txt; cat $RUN/versions.txt

# ---------- 5. benchmark ----------
target_for() { local c=$1 s=$2 m=$3 i=${IDX[$2]}
  [ $m != grpc ] && [ $m != grpcweb ] && [ $m != grpcws ] && [ $c = netcore ] && [ $s = php ] && i=7   # .NET caller uses the phpv module
  case $m in
    gc-ws) echo "4710$i ws://localhost:4710$i/ws" ;;
    gc-h2) echo "4740$i http://127.0.0.1:4740$i/h2" ;;
    grpc) [ $c = python ] || [ $c = node ] && echo "4750$i 127.0.0.1:4750$i" || echo "4750$i http://127.0.0.1:4750$i" ;;
    grpcweb) echo "4760$i http://127.0.0.1:4760$i" ;;
    grpcws) echo "4770$i http://127.0.0.1:4770$i" ;;
  esac; }
cmd_for() { local c=$1 s=$2 m=$3 tgt=$4 mode=$3; [[ $m == gc-* ]] && mode=graft
  case $c in
    node) if [ $mode = graft ]; then echo "node $G/callers/node/bench.mjs graft $s $tgt $(ls -d $G/callers/node/g-$s/node_modules/@graft/*)"; else echo "node $G/callers/node/bench.mjs $mode $s $tgt"; fi ;;
    netcore) echo "dotnet $NC/bin/Release/net8.0/GrpcBench.dll $mode $s $tgt" ;;
    python) echo "$G/callers/python/venv/bin/python $G/callers/python/bench.py $mode $s $tgt" ;;
  esac; }
modes_for() { echo "gc-ws gc-h2 grpc grpcweb $([ $1 = node ] && echo grpcws)"; }
run_one() { local c=$1 s=$2 m=$3; read port tgt < <(target_for $c $s $m); local cmd=$(cmd_for $c $s $m $tgt) out
  out=$(cd $G/callers/$c && timeout 180 $cmd 2>>$RUN/stderr-$c-$s-$m.log | grep -a '^{' | tail -1)
  if [ -n "$out" ]; then echo "$out" | sed "s/\"mode\":[^,]*/\"mode\":\"$m\"/; s/}\$/,\"rep\":$r,\"serverPid\":\"$(pids_on $port)\"}/" >> $RUN/results.jsonl
  else echo "{\"caller\":\"$c\",\"server\":\"$s\",\"mode\":\"$m\",\"rep\":$r,\"error\":\"$(tail -c 300 $RUN/stderr-$c-$s-$m.log | tr -d '\n\"\\' | tr -c '[:print:]' ' ')\"}" >> $RUN/results.jsonl; fi
  echo "$c->$s $m: $out"; }
for r in $(seq $REPS); do log "rep $r"
  for s in $SERVERS; do for c in $CALLERS; do for m in $(modes_for $c); do run_one $c $s $m; done; done; done
done

# ---------- 6. connection proof: TCP connect() count to the target port during one full run (caller -> java) ----------
for c in $CALLERS; do for m in $(modes_for $c); do read port tgt < <(target_for $c java $m)
  (cd $G/callers/$c && strace -f -qq -e trace=connect -e signal=none -o $RUN/strace-$c-java-$m.txt $(cmd_for $c java $m $tgt) > $RUN/strace-$c-java-$m.out 2>&1)
  # count only connect() on TCP sockets that did not fail with ECONNREFUSED; UDP getaddrinfo probes return 0 immediately and are listed too
  log "strace $c->java $m: connect() lines to :$port = $(grep -c "htons($port)" $RUN/strace-$c-java-$m.txt) (EINPROGRESS/0: $(grep "htons($port)" $RUN/strace-$c-java-$m.txt | grep -cE '= 0$|EINPROGRESS'))  $(grep -a '^{' $RUN/strace-$c-java-$m.out | tail -1)"
done; done
echo "loadavg after: $(cat /proc/loadavg)" >> $RUN/versions.txt
python3 $G/report-grpc.py $RUN | tee $RUN/report.md
[ "${KEEP:-0}" = 1 ] || stop_all
log "done: $RUN"
