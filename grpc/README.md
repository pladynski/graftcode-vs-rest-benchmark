# Graftcode vs gRPC

The same workload as the REST comparison in the repository root, compared with gRPC over several transports. Everything here is reproducible with `./run-grpc.sh`.

![results](../image/graftcode-vs-grpc.png)

## Method

- **Operation:** `add(a, b)` on integers. The gRPC servers implement `bench.Calc/Add` from [`proto/bench.proto`](proto/bench.proto); the Graftcode servers are the modules in `../servers/`.
- **Per run:** a fresh caller process makes 1 first call (timed separately), 50 warm-up calls, then 1000 sequential timed calls. Every result is checked.
- **Repetitions:** 5 runs per pair and transport, interleaved across all pairs and transports. Tables show the median, ms per 1000 calls.
- **Connections:** each caller creates one client / channel / graft configuration per process and reuses it for all calls. Graftcode runs use `stateless = true`.
  - The connection count to the target port is checked with `ss` at the end of every run.
  - `strace` counts TCP `connect()` calls for one full run per caller and transport (`results/.../strace-*.txt`).
  - Every transport uses exactly one TCP connection per run, except gRPC-Web over WebSocket (see below).
- **Process layout:** callers, servers and proxies are separate processes on localhost.

### Transports

| group | label | what runs |
|---|---|---|
| HTTP/1.1 | Graftcode WebSocket | gg 1.5.1 WebSocket endpoint (`ws://…/ws`, HTTP/1.1 Upgrade) |
| HTTP/1.1 | gRPC-Web | Envoy 1.40.2 (`envoy.filters.http.grpc_web`, HTTP/1.1 downstream, HTTP/2 upstream) in front of each gRPC server |
| HTTP/2 | Graftcode HTTP/2 | gg 1.5.1 `--http2Server --http2Port` (h2c, `http://…/h2`) |
| HTTP/2 | gRPC | native gRPC over h2c, directly to the server |
| WebSocket | Graftcode WebSocket | same measurement as in the HTTP/1.1 group |
| WebSocket | gRPC-Web over WebSocket | improbable-eng `grpcwebproxy` v0.15.0 `--use_websockets` in front of each gRPC server |

Notes on the transports:
- **Graftcode WebSocket over HTTP/2 (RFC 8441)** was checked and is not available: gg's HTTP/2 listener does not advertise `SETTINGS_ENABLE_CONNECT_PROTOCOL`, and its WebSocket port speaks HTTP/1.1. The Graftcode WebSocket numbers therefore use WebSocket over HTTP/1.1 and appear in both the HTTP/1.1 and the WebSocket comparison.
- **gRPC-Web over WebSocket** uses the improbable-eng protocol. Its client library (`@improbable-eng/grpc-web` `WebsocketTransport`) exists for JavaScript only, so only the Node caller has numbers; .NET and Python are n/a.
  - That transport opens one WebSocket per call: `strace` shows 1051 TCP connects per run (1 + 50 + 1000).
- **gRPC-Web proxying:** for gRPC-Web every server sits behind the same proxy (Envoy), so these numbers include one extra local hop compared with direct gRPC.

### Clients and servers

| | Graftcode | gRPC (HTTP/2) | gRPC-Web (HTTP/1.1) | gRPC over WebSocket |
|---|---|---|---|---|
| Node 24 caller | generated npm graft (hypertube-nodejs-sdk 3.2.2) | @grpc/grpc-js 1.14.7 | @connectrpc/connect-node 2.3.0 `createGrpcWebTransport({httpVersion: "1.1"})` | @improbable-eng/grpc-web 0.15.0 WebsocketTransport |
| .NET 8 caller | generated NuGet graft (Hypertube .NET SDK 3.2.1) | Grpc.Net.Client 2.85.0 | Grpc.Net.Client.Web 2.85.0 (`GrpcWebMode.GrpcWeb`, HTTP/1.1) | n/a |
| Python 3.13 caller | generated pip graft (hypertube-python-sdk 3.2.2) | grpcio 1.86.0 | sonora 0.2.3 (urllib3 keep-alive) | n/a |

| server | gRPC server |
|---|---|
| Java 21 | grpc-java 1.86.0 (Netty) |
| .NET 8 | Grpc.AspNetCore 2.85.0 (Kestrel, HTTP/2) |
| Python 3.13 | grpcio 1.86.0 (thread pool, 4 workers) |
| Node 24 | @grpc/grpc-js 1.14.7 |
| PHP | RoadRunner 3.3.1 + spiral/roadrunner-grpc 3.8.1 on PHP 8.4 (4 workers); the Graftcode PHP module runs on PHP 8.5 ZTS inside gg |
| Ruby 3.3 | grpc gem 1.86.0 |

All versions are in `results/run-20261202-015538/versions.txt`.

## Results (2026-12-02, 8 vCPU Intel Xeon, Linux 6.12)

ms per 1000 sequential calls, median of 5 runs (Graftcode / gRPC). Min/max, first-call times and connection counts are in [`results/run-20261202-015538/report.md`](results/run-20261202-015538/report.md).

### HTTP/1.1: Graftcode WebSocket vs gRPC-Web
| caller \ server | Java | .NET | Python | Node | PHP | Ruby |
|---|---|---|---|---|---|---|
| **Node** Graftcode WS / gRPC-Web | 138.7 / 808.6 | 136.4 / 930.9 | 311.2 / 1080.2 | 214.0 / 800.5 | 156.3 / 988.2 | 168.1 / 1171.3 |
| **.NET 8** Graftcode WS / gRPC-Web | 131.0 / 340.3 | 126.2 / 342.2 | 272.2 / 478.1 | 192.2 / 316.8 | 149.8 / 446.0 | 165.7 / 499.8 |
| **Python** Graftcode WS / gRPC-Web | 193.3 / 496.3 | 166.6 / 474.1 | 323.5 / 703.4 | 247.3 / 457.3 | 183.1 / 709.8 | 209.9 / 820.1 |

### HTTP/2: Graftcode HTTP/2 vs native gRPC
| caller \ server | Java | .NET | Python | Node | PHP | Ruby |
|---|---|---|---|---|---|---|
| **Node** Graftcode HTTP/2 / gRPC | 273.9 / 311.4 | 275.5 / 333.2 | 501.3 / 473.2 | 502.7 / 318.7 | 277.5 / 452.2 | 303.0 / 558.6 |
| **.NET 8** Graftcode HTTP/2 / gRPC | 255.1 / 228.3 | 234.9 / 201.2 | 449.1 / 379.5 | 308.1 / 254.7 | 267.3 / 346.9 | 290.6 / 357.6 |
| **Python** Graftcode HTTP/2 / gRPC | 511.1 / 165.9 | 524.9 / 178.2 | 640.0 / 293.4 | 535.1 / 186.3 | 479.8 / 282.7 | 486.7 / 306.7 |

Graftcode WebSocket for the same pairs (WebSocket over HTTP/1.1):

| caller \ server | Java | .NET | Python | Node | PHP | Ruby |
|---|---|---|---|---|---|---|
| **Node** Graftcode WS | 138.7 | 136.4 | 311.2 | 214.0 | 156.3 | 168.1 |
| **.NET 8** Graftcode WS | 131.0 | 126.2 | 272.2 | 192.2 | 149.8 | 165.7 |
| **Python** Graftcode WS | 193.3 | 166.6 | 323.5 | 247.3 | 183.1 | 209.9 |

### WebSocket: Graftcode WebSocket vs gRPC-Web over WebSocket (Node caller)
| caller \ server | Java | .NET | Python | Node | PHP | Ruby |
|---|---|---|---|---|---|---|
| **Node** Graftcode WS / gRPC-Web over WS | 138.7 / 1411.9 | 136.4 / 1359.4 | 311.2 / 1600.3 | 214.0 / 1502.1 | 156.3 / 1488.1 | 168.1 / 1684.0 |

### Fastest
- Overall: .NET 8 → .NET, Graftcode WebSocket, 126.2 ms.
- HTTP/1.1: Graftcode WebSocket .NET 8 → .NET 126.2 ms; gRPC-Web .NET 8 → Node 316.8 ms.
- HTTP/2: native gRPC Python → Java 165.9 ms; Graftcode HTTP/2 .NET 8 → .NET 234.9 ms.
- WebSocket: Graftcode WebSocket .NET 8 → .NET 126.2 ms; gRPC-Web over WebSocket Node → .NET 1359.4 ms.

## Reproduce

Prerequisites: everything listed in the root README, plus `composer`, `php8.4-cli`, `unzip`, Ruby gems `grpc` and `grpc-tools` (`gem install grpc grpc-tools`). Envoy, grpcwebproxy, RoadRunner, protoc-gen-php-grpc and protoc are downloaded into `tools-bin/` by the script.

```bash
cd grpc
./run-grpc.sh           # REPS=5 N=1000 WARM=50; KEEP=1 leaves everything running
```

Output: `logs/run-<timestamp>/` with `results.jsonl`, `report.md`, `versions.txt`, `runner.log`, `envoy.yaml` and `strace-*.txt`.

Ports (index 1–6 = Java, .NET, Python, Node, PHP, Ruby):

| | port |
|---|---|
| gg WebSocket | 4710x |
| gg HTTP/2 | 4740x |
| gRPC | 4750x |
| Envoy gRPC-Web | 4760x |
| grpcwebproxy WebSocket | 4770x |

The .NET caller's Graftcode runs against the PHP module in `../servers/phpv` (port 47107 / 47407); the other callers use `../servers/php`. The script renames the two parameters of the generated Python graft for the PHP module to `(a, b)`.
