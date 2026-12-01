## 1000 sequential calls, median of runs [min-max] ms; per-call avg µs (median)

| caller → server | Graftcode ms | Graftcode µs/call | REST ms | REST µs/call | REST/Graftcode | first call GC / REST ms | conns GC / REST |
|---|---|---|---|---|---|---|---|
| JavaScript (Node) → java | 117.6 [96.8-157.7] | 118 | 282.2 [260.4-431.0] | 282 | 2.40x | 16.9 / 34.9 | 1 / 2 |
| JavaScript (Node) → netcore | 96.2 [88.3-168.1] | 96 | 299.8 [291.6-375.7] | 300 | 3.12x | 17.2 / 35.8 | 1 / 2 |
| JavaScript (Node) → python | 267.9 [202.4-283.7] | 268 | 504.2 [460.8-535.8] | 504 | 1.88x | 17.8 / 35.9 | 1 / 2 |
| JavaScript (Node) → node | 141.7 [140.5-305.1] | 142 | 270.6 [258.0-286.2] | 271 | 1.91x | 18.6 / 32.8 | 1 / 2 |
| JavaScript (Node) → php | 120.2 [105.6-124.1] | 120 | 294.8 [283.9-447.5] | 295 | 2.45x | 17.6 / 36.6 | 1 / 2 |
| JavaScript (Node) → ruby | 120.7 [113.8-127.2] | 121 | 347.2 [319.1-364.7] | 347 | 2.88x | 17.7 / 33.5 | 1 / 2 |
| .NET 8 → java | 96.1 [84.9-124.4] | 96 | 60.9 [50.0-85.0] | 61 | 0.63x | 149.5 / 72.9 | 1 / 1 |
| .NET 8 → netcore | 93.8 [82.2-105.8] | 94 | 67.7 [61.9-107.4] | 68 | 0.72x | 159.5 / 76.5 | 1 / 1 |
| .NET 8 → python | 209.6 [179.3-221.4] | 210 | 228.6 [226.0-243.2] | 229 | 1.09x | 151.0 / 79.5 | 1 / 1 |
| .NET 8 → node | 130.9 [124.3-145.7] | 131 | 54.0 [49.0-56.8] | 54 | 0.41x | 158.1 / 74.6 | 1 / 1 |
| .NET 8 → php | N/A | N/A | 92.7 [91.1-113.8] | 93 | - | - / 73.5 | - / 1 |
| .NET 8 → ruby | 115.1 [110.9-117.5] | 115 | 188.2 [171.8-204.0] | 188 | 1.64x | 148.4 / 72.4 | 1 / 1 |
| Python → java | 136.5 [124.3-159.5] | 136 | 386.9 [374.2-397.0] | 387 | 2.83x | 15.5 / 1.6 | 1 / 1 |
| Python → netcore | 123.4 [113.1-157.2] | 123 | 438.6 [426.3-609.7] | 439 | 3.55x | 15.9 / 2.0 | 1 / 1 |
| Python → python | 272.1 [245.6-287.3] | 272 | 598.4 [590.8-625.2] | 598 | 2.20x | 16.4 / 2.5 | 1 / 1 |
| Python → node | 183.1 [171.4-197.5] | 183 | 395.0 [384.8-443.4] | 395 | 2.16x | 16.7 / 1.7 | 1 / 1 |
| Python → php | 159.0 [136.1-172.2]* | 159 | 436.7 [413.1-459.0] | 437 | 2.75x | 16.2 / 1.9 | 1 / 1 |
| Python → ruby | 168.6 [147.8-176.2] | 169 | 562.3 [504.1-610.5] | 562 | 3.34x | 16.4 / 2.2 | 1 / 1 |

## Lower-level REST client baseline (node:http Agent keepAlive maxSockets=1 / Python http.client one connection)

| caller → server | Graftcode ms | REST raw-client ms | raw/Graftcode | conns |
|---|---|---|---|---|
| JavaScript (Node) → java | 117.6 | 91.7 [81.3-119.0] | 0.78x | 1 |
| JavaScript (Node) → netcore | 96.2 | 103.8 [94.2-131.4] | 1.08x | 1 |
| JavaScript (Node) → python | 267.9 | 236.8 [224.1-238.2] | 0.88x | 1 |
| JavaScript (Node) → node | 141.7 | 80.4 [79.6-99.0] | 0.57x | 1 |
| JavaScript (Node) → php | 120.2 | 104.1 [99.2-123.3] | 0.87x | 1 |
| JavaScript (Node) → ruby | 120.7 | 128.2 [123.7-136.7] | 1.06x | 1 |
| Python → java | 136.5 | 83.9 [74.7-103.6] | 0.61x | 1 |
| Python → netcore | 123.4 | 94.5 [91.8-97.0] | 0.77x | 1 |
| Python → python | 272.1 | 224.6 [212.0-231.6] | 0.83x | 1 |
| Python → node | 183.1 | 79.0 [73.7-82.0] | 0.43x | 1 |
| Python → php | 159.0 | 101.8 [99.1-102.8] | 0.64x | 1 |
| Python → ruby | 168.6 | 111.7 [109.7-135.8] | 0.66x | 1 |

* = Python graft for PHP module generated invalid (duplicate `unnamed_var` params); measured with a 1-line local rename to (a, b).

Fastest overall: netcore → node via REST: 54.0 ms
Fastest Graftcode: netcore → netcore: 93.8 ms
Fastest REST: netcore → node: 54.0 ms
Fastest REST with raw client: python → node: 79.0 ms
Graftcode faster in 14/17 pairs measured both ways

Errors / N/A:
- netcore → php (graft): ./callers/netcore/Program.cs:line 30   at Program.<Main>(String[] args)Unhandled exception. System.ArgumentException: no graft for php   at Program.<Main>$(String[] args) in ./callers/netcore/Program.

Per-pair caller PIDs / server PID (graft):
- node→java: caller pids 530534 532114 533526 534941 536514; gg pid 529153
- node→netcore: caller pids 530790 532342 533766 535169 536744; gg pid 529156
- node→python: caller pids 531166 532576 533995 535398 536978; gg pid 529160
- node→node: caller pids 531410 532822 534237 535643 537222; gg pid 529162
- node→php: caller pids 531647 533052 534466 535901 537453; gg pid 529166
- node→ruby: caller pids 531859 533287 534689 536262 537673; gg pid 529168
- netcore→java: caller pids 530639 532204 533619 535032 536607; gg pid 529153
- netcore→netcore: caller pids 530887 532437 533857 535256 536843; gg pid 529156
- netcore→python: caller pids 531271 532672 534088 535501 537068; gg pid 529160
- netcore→node: caller pids 531501 532915 534327 535759 537314; gg pid 529162
- netcore→ruby: caller pids 531956 533378 534786 536365 537770; gg pid 529168
- python→java: caller pids 530725 532276 533688 535098 536676; gg pid 529153
- python→netcore: caller pids 530953 532514 533924 535329 536909; gg pid 529156
- python→python: caller pids 531342 532746 534168 535572 537145; gg pid 529160
- python→node: caller pids 531574 532984 534400 535838 537381; gg pid 529162
- python→php: caller pids 531794 533196 534624 536051 537600; gg pid 529166
- python→ruby: caller pids 532038 533454 534857 536440 537842; gg pid 529168
