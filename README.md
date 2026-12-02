# Graftcode vs REST: 1000-call benchmark

This benchmark compares [Graftcode](https://graftcode.com) with plain REST/JSON for the same small remote call, across 3 caller languages and 6 server languages. Everything needed to reproduce it is in this repository.

![results](image/graftcode-vs-rest-plain.png)

## What is measured

- **Operation:** `Calc.add(a, b)` on integers. Every server implements the same method; the REST servers expose it as `POST /add {"a":..,"b":..} -> {"result":..}`.
- **Callers:** JavaScript (Node.js 24), .NET 8, Python 3.13.
- **Servers:** Java 21, .NET 8, Python 3.13, Node.js 24, PHP 8.5, Ruby 3.3.
- **Per run:** a fresh caller process makes 1 first call (timed separately, includes connection setup), 50 warm-up calls (not timed), then **1000 sequential calls** (timed). Every result is checked.
- **Repetitions:** 5 runs per pair and transport, interleaved (rep 1 of every pair, then rep 2, ...). Tables show the median and [min-max].
- **Process layout:** caller and server are always separate processes on localhost, on different ports.

### Graftcode side
- Each server module is hosted by **Graftcode Gateway `gg` 1.5.1** (one gg process per server).
- Callers use the graft packages that grft.dev generates for that module (npm for Node, pip for Python, NuGet for .NET). The install commands are read at run time from each gg's `/npm`, `/pypi` and `/nuget` endpoints (the registry URLs are per gateway run, so none are stored in the repo).
- `GraftConfig.stateless = true`. Each caller process creates the graft client once and reuses the same WebSocket for all calls; it is never closed or recreated between calls. `strace` shows exactly one TCP `connect()` to gg per 1050-call run (`results/.../strace-*.txt`). The Python file lists 3 `connect()` calls to the port: the first two return immediately and are glibc `getaddrinfo` address-sorting probes on 127.0.0.1 and ::1, and the third is the single TCP connection.

### REST side (keep-alive everywhere)
| caller | client |
|---|---|
| Node | global `fetch` (undici, keep-alive pool) |
| .NET | one shared `HttpClient` (`SocketsHttpHandler`) |
| Python | `requests.Session` |

| server | REST implementation |
|---|---|
| Java | JDK `com.sun.net.httpserver` (`-Dsun.net.httpserver.nodelay=true`) |
| .NET | ASP.NET Core minimal API (Kestrel) |
| Python | FastAPI + uvicorn[standard] (uvloop, httptools) |
| Node | `node:http` |
| PHP | nginx + php-fpm |
| Ruby | Puma + Rack |

The suite also runs a lower-level REST client baseline (Node `node:http` Agent with keepAlive and 1 socket, Python `http.client` with one connection). Those numbers are in `results/run-20261201-093950/report.md`.

## Results (2026-12-01, 8 vCPU Intel Xeon, Linux 6.12)

Time for 1000 sequential calls, ms, median of 5 runs. REST/Graftcode > 1 means Graftcode was faster.

| caller \ server | Java | .NET | Python | Node | PHP | Ruby |
|---|---|---|---|---|---|---|
| **Node** Graftcode / REST | 117.6 / 282.2 | 96.2 / 299.8 | 267.9 / 504.2 | 141.7 / 270.6 | 120.2 / 294.8 | 120.7 / 347.2 |
| REST/Graftcode | 2.40x | 3.12x | 1.88x | 1.91x | 2.45x | 2.88x |
| **.NET 8** Graftcode / REST | 96.1 / 60.9 | 93.8 / 67.7 | 209.6 / 228.6 | 130.9 / 54.0 | 133.6 / 95.1 | 115.1 / 188.2 |
| REST/Graftcode | 0.63x | 0.72x | 1.09x | 0.41x | 0.71x | 1.64x |
| **Python** Graftcode / REST | 136.5 / 386.9 | 123.4 / 438.6 | 272.1 / 598.4 | 183.1 / 395.0 | 159.0 / 436.7 | 168.6 / 562.3 |
| REST/Graftcode | 2.83x | 3.55x | 2.20x | 2.16x | 2.75x | 3.34x |

Per-call average in µs is the same number as the ms value (1000 calls). Min/max, first-call times and connection counts are in the reports:

- `results/run-20261201-093950/`: main run (all pairs). Contains `results.jsonl` (one line per run, with caller and server PIDs), `report.md`, `versions.txt`, `runner.log` and `strace-*.txt`.
- `results/followup-net-php-20261201-114044/`: .NET → PHP Graftcode and REST, measured in the same session with the same method (5 interleaved runs, 50 warm-up, 1000 calls).

## Reproduce

### Prerequisites (Linux x86_64; tested on Debian 13)
- `gg` 1.5.1 on PATH (Graftcode Gateway, see graftcode.com/docs)
- JDK 21 + Maven
- .NET SDK 8 in `~/.dotnet` (gg's .NET host needs `DOTNET_ROOT`; the scripts set it)
- Node.js 24 + npm
- Python 3.13 with `python3-venv` and `libpython3-dev` (gg's Python host needs libpython)
- Ruby 3.3 + `gem install puma rack`
- `nginx` and `php8.4-fpm` (for the PHP REST server)
- A thread-safe (ZTS) PHP 8.5 embed library for gg's PHP host: `./build-php-zts.sh` builds it into `/opt/php-zts-8.5` (needs build tools; `run-all.sh` calls it if missing). gg finds it through `HYPERTUBE_PHP_RUNTIME_PATH`.
- `ss` (iproute2), `strace`, `curl`

### Run
```bash
./run-all.sh            # REPS=5 N=1000 WARM=50 by default; KEEP=1 leaves the servers running
```
The script:
1. builds the server modules and REST servers;
2. starts the gg servers, each in its own working directory;
3. installs the generated grafts (npm/pip/NuGet) using the commands each gg prints;
4. starts the REST servers;
5. records versions;
6. runs the interleaved matrix;
7. writes `logs/run-<timestamp>/results.jsonl` and `report.md`.

`./followup-net-php.sh` (after `KEEP=1 ./run-all.sh`) repeats the .NET → PHP pair, the PHP REST pair and a Node → PHP control for both PHP module shapes.

### Ports
| | Java | .NET | Python | Node | PHP | Ruby |
|---|---|---|---|---|---|---|
| gg WebSocket | 47101 | 47102 | 47103 | 47104 | 47105 (`servers/php`), 47107 (`servers/phpv`) | 47106 |
| REST | 47301 | 47302 | 47303 | 47304 | 47305 | 47306 |

gg's HTTP port is the WebSocket port + 100.

### PHP modules
The PHP server comes in two variants: `servers/php` has `Bench\Calc::add(int $a, int $b)`, and `servers/phpv` has `BenchV\Calc::add(array $ab)` (same `a + b`). Node and Python callers use `servers/php`; the .NET caller uses `servers/phpv`. In the same session, Node → PHP took 143.8 ms with `servers/php` and 131.4 ms with `servers/phpv`.

## Graftcode vs gRPC

A second suite in [`grpc/`](grpc/README.md) compares Graftcode with gRPC using the same callers, servers and method: gRPC-Web over HTTP/1.1, native gRPC over HTTP/2, Graftcode over HTTP/2, and gRPC-Web over WebSocket.

## Layout
```
servers/<lang>/      modules hosted by gg (Graftcode side)
rest/<lang>/         REST servers
callers/node/bench.mjs, callers/python/bench.py, callers/netcore/   benchmark callers (graft | rest | resthttp)
run-all.sh, start-rest.sh, followup-net-php.sh, build-php-zts.sh, report.py
results/             raw results and reports from the published run
image/               chart
```
