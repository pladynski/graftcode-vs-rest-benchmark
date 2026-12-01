#!/bin/bash
# Starts the 6 REST servers (each its own process) on ports 47301-47306
B=$(cd "$(dirname "$0")" && pwd); R=$B/rest; L=$B/logs; mkdir -p $L
# nginx needs an absolute SCRIPT_FILENAME: render config from template
sed "s#@REST_PHP_DIR@#$R/php#" $R/php/nginx.conf.template > /tmp/bench-nginx.conf
export DOTNET_ROOT=$HOME/.dotnet DOTNET_CLI_TELEMETRY_OPTOUT=1
cd $R/java    && setsid java -Dsun.net.httpserver.nodelay=true -cp out RestServer 47301                        > $L/rest-java.log 2>&1 < /dev/null &
cd $R/netcore && setsid $DOTNET_ROOT/dotnet bin/Release/net8.0/RestNet.dll 47302 > $L/rest-netcore.log 2>&1 < /dev/null &
cd $R/python  && setsid venv/bin/uvicorn app:app --host 127.0.0.1 --port 47303 --log-level warning --no-access-log > $L/rest-python.log 2>&1 < /dev/null &
cd $R/node    && setsid node server.js 47304                                  > $L/rest-node.log 2>&1 < /dev/null &
cd $R/php     && setsid /usr/sbin/php-fpm8.4 -y $R/php/php-fpm.conf > $L/rest-php-fpm.log 2>&1 < /dev/null &
sleep 1
cd $R/php     && setsid /usr/sbin/nginx -c /tmp/bench-nginx.conf -e /tmp/bench-nginx-error.log > $L/rest-php-nginx.log 2>&1 < /dev/null &
cd $R/ruby    && setsid puma -b tcp://127.0.0.1:47306 -t 1:5 -e production config.ru > $L/rest-ruby.log 2>&1 < /dev/null &
for p in 47301 47302 47303 47304 47305 47306; do
  for i in $(seq 60); do curl -sf -XPOST -H 'content-type: application/json' -d '{"a":1,"b":2}' http://127.0.0.1:$p/add >/dev/null && break; sleep 0.5; done
  echo "port $p: $(curl -s -XPOST -H 'content-type: application/json' -d '{"a":1,"b":2}' http://127.0.0.1:$p/add) pid=$(ss -ltnpH "sport = :$p" | grep -oP 'pid=\K[0-9]+' | sort -u | xargs)"
done
