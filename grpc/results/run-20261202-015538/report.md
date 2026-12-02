# Graftcode vs gRPC: 1000 sequential calls, ms, median [min-max] of 5 runs

## HTTP/1.1

| caller → server | Graftcode WebSocket | gRPC-Web (HTTP/1.1, Envoy) |
|---|---|---|
| Node → Java | 138.7 [126.3-221.6] | 808.6 [710.6-973.3] |
| Node → .NET | 136.4 [112.3-199.7] | 930.9 [780.5-1028.5] |
| Node → Python | 311.2 [261.3-368.6] | 1080.2 [969.0-1181.7] |
| Node → Node | 214.0 [177.2-296.3] | 800.5 [772.8-983.3] |
| Node → PHP | 156.3 [136.6-172.8] | 988.2 [935.2-1082.0] |
| Node → Ruby | 168.1 [152.3-223.2] | 1171.3 [1111.5-1293.5] |
| .NET 8 → Java | 131.0 [117.9-143.1] | 340.3 [293.9-487.4] |
| .NET 8 → .NET | 126.2 [114.0-134.7] | 342.2 [304.0-387.0] |
| .NET 8 → Python | 272.2 [223.8-304.9] | 478.1 [414.1-628.7] |
| .NET 8 → Node | 192.2 [159.2-235.4] | 316.8 [302.1-342.0] |
| .NET 8 → PHP | 149.8 [124.4-250.6] | 446.0 [405.0-506.1] |
| .NET 8 → Ruby | 165.7 [139.1-201.1] | 499.8 [470.1-528.1] |
| Python → Java | 193.3 [166.4-210.2] | 496.3 [431.4-595.3] |
| Python → .NET | 166.6 [146.3-184.8] | 474.1 [412.9-529.0] |
| Python → Python | 323.5 [280.4-343.3] | 703.4 [639.2-742.5] |
| Python → Node | 247.3 [212.7-311.2] | 457.3 [428.4-498.7] |
| Python → PHP | 183.1 [181.0-256.9] | 709.8 [611.4-769.9] |
| Python → Ruby | 209.9 [183.0-258.6] | 820.1 [706.3-915.4] |

Fastest in group: .NET 8 → .NET via Graftcode WebSocket: 126.2 ms
- fastest Graftcode WebSocket: .NET 8 → .NET 126.2 ms
- fastest gRPC-Web (HTTP/1.1, Envoy): .NET 8 → Node 316.8 ms

## HTTP/2 (and WebSocket)

| caller → server | Graftcode HTTP/2 | Graftcode WebSocket | gRPC (HTTP/2) | gRPC-Web over WebSocket (grpcwebproxy) |
|---|---|---|---|---|
| Node → Java | 273.9 [235.7-299.6] | 138.7 [126.3-221.6] | 311.4 [268.0-690.8] | 1411.9 [1314.0-1529.0] |
| Node → .NET | 275.5 [252.5-419.5] | 136.4 [112.3-199.7] | 333.2 [300.4-390.5] | 1359.4 [1310.6-1552.6] |
| Node → Python | 501.3 [421.7-640.4] | 311.2 [261.3-368.6] | 473.2 [378.0-545.6] | 1600.3 [1499.6-1676.8] |
| Node → Node | 502.7 [326.8-557.1] | 214.0 [177.2-296.3] | 318.7 [269.9-357.3] | 1502.1 [1447.7-1579.3] |
| Node → PHP | 277.5 [264.2-323.0] | 156.3 [136.6-172.8] | 452.2 [390.8-535.7] | 1488.1 [1441.8-1767.6] |
| Node → Ruby | 303.0 [239.3-321.4] | 168.1 [152.3-223.2] | 558.6 [527.0-608.1] | 1684.0 [1523.0-1776.0] |
| .NET 8 → Java | 255.1 [231.8-259.5] | 131.0 [117.9-143.1] | 228.3 [205.8-292.4] | n/a (no client) |
| .NET 8 → .NET | 234.9 [213.3-327.7] | 126.2 [114.0-134.7] | 201.2 [174.4-284.5] | n/a (no client) |
| .NET 8 → Python | 449.1 [368.4-507.5] | 272.2 [223.8-304.9] | 379.5 [302.9-426.4] | n/a (no client) |
| .NET 8 → Node | 308.1 [301.1-414.8] | 192.2 [159.2-235.4] | 254.7 [215.1-264.8] | n/a (no client) |
| .NET 8 → PHP | 267.3 [226.7-314.1] | 149.8 [124.4-250.6] | 346.9 [312.5-392.2] | n/a (no client) |
| .NET 8 → Ruby | 290.6 [262.0-343.1] | 165.7 [139.1-201.1] | 357.6 [325.2-385.2] | n/a (no client) |
| Python → Java | 511.1 [455.7-632.9] | 193.3 [166.4-210.2] | 165.9 [154.3-200.3] | n/a (no client) |
| Python → .NET | 524.9 [361.9-585.4] | 166.6 [146.3-184.8] | 178.2 [156.4-200.7] | n/a (no client) |
| Python → Python | 640.0 [603.9-670.7] | 323.5 [280.4-343.3] | 293.4 [276.1-350.2] | n/a (no client) |
| Python → Node | 535.1 [484.4-649.7] | 247.3 [212.7-311.2] | 186.3 [178.7-291.4] | n/a (no client) |
| Python → PHP | 479.8 [395.4-526.1] | 183.1 [181.0-256.9] | 282.7 [258.1-317.9] | n/a (no client) |
| Python → Ruby | 486.7 [429.3-672.9] | 209.9 [183.0-258.6] | 306.7 [265.4-323.0] | n/a (no client) |

Fastest in group: .NET 8 → .NET via Graftcode WebSocket: 126.2 ms
- fastest Graftcode HTTP/2: .NET 8 → .NET 234.9 ms
- fastest Graftcode WebSocket: .NET 8 → .NET 126.2 ms
- fastest gRPC (HTTP/2): Python → Java 165.9 ms
- fastest gRPC-Web over WebSocket (grpcwebproxy): Node → .NET 1359.4 ms

Fastest overall: .NET 8 → .NET via Graftcode WebSocket: 126.2 ms

## First call (ms, median) and connections to the target port at the end of the run

| caller → server | Graftcode WebSocket | Graftcode HTTP/2 | gRPC (HTTP/2) | gRPC-Web (HTTP/1.1, Envoy) | gRPC-Web over WebSocket (grpcwebproxy) |
|---|---|---|---|---|---|
| Node → Java | 23.8 / conns 1 | 17.9 / conns 1 | 24.1 / conns 1 | 23.5 / conns 1 | 43.8 / conns 0 |
| Node → .NET | 22.5 / conns 1 | 18.7 / conns 1 | 22.3 / conns 1 | 15.6 / conns 1 | 50.5 / conns 0 |
| Node → Python | 23.3 / conns 1 | 17.9 / conns 1 | 24.9 / conns 1 | 15.1 / conns 1 | 43.6 / conns 0 |
| Node → Node | 24.6 / conns 1 | 18.9 / conns 1 | 23.9 / conns 1 | 18.6 / conns 1 | 48.2 / conns 0 |
| Node → PHP | 22.8 / conns 1 | 17.2 / conns 1 | 29.7 / conns 1 | 15.8 / conns 1 | 44.3 / conns 0 |
| Node → Ruby | 22.4 / conns 1 | 17.7 / conns 1 | 23.2 / conns 1 | 15.4 / conns 1 | 46.8 / conns 0 |
| .NET 8 → Java | 220.3 / conns 1 | 190.1 / conns 1 | 92.1 / conns 1 | 84.2 / conns 1 | - |
| .NET 8 → .NET | 189.6 / conns 1 | 187.0 / conns 1 | 84.4 / conns 1 | 81.2 / conns 1 | - |
| .NET 8 → Python | 194.0 / conns 1 | 207.4 / conns 1 | 85.3 / conns 1 | 76.1 / conns 1 | - |
| .NET 8 → Node | 200.2 / conns 1 | 180.6 / conns 1 | 85.1 / conns 1 | 80.3 / conns 1 | - |
| .NET 8 → PHP | 196.4 / conns 1 | 184.7 / conns 1 | 85.3 / conns 1 | 77.8 / conns 1 | - |
| .NET 8 → Ruby | 195.5 / conns 1 | 179.3 / conns 1 | 93.2 / conns 1 | 77.9 / conns 1 | - |
| Python → Java | 20.5 / conns 1 | 21.1 / conns 1 | 4.1 / conns 1 | 3.5 / conns 1 | - |
| Python → .NET | 23.2 / conns 1 | 22.6 / conns 1 | 2.4 / conns 1 | 3.3 / conns 1 | - |
| Python → Python | 20.1 / conns 1 | 21.9 / conns 1 | 2.7 / conns 1 | 4.2 / conns 1 | - |
| Python → Node | 20.7 / conns 1 | 20.7 / conns 1 | 2.8 / conns 1 | 3.5 / conns 1 | - |
| Python → PHP | 19.9 / conns 1 | 21.4 / conns 1 | 2.3 / conns 1 | 4.0 / conns 1 | - |
| Python → Ruby | 20.9 / conns 1 | 22.2 / conns 1 | 3.4 / conns 1 | 4.4 / conns 1 | - |
