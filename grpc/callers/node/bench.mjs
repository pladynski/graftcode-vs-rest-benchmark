// Usage: node bench.mjs <mode> <server> <target> [graftPkgDir]
//   graft   : Graftcode graft client; target ws://host:port/ws (WebSocket) or http://host:port/h2 (HTTP/2)
//   grpc    : native gRPC over HTTP/2 (@grpc/grpc-js), target host:port
//   grpcweb : gRPC-Web over HTTP/1.1 (@connectrpc/connect-node createGrpcWebTransport, httpVersion "1.1"), target http://host:port
//   grpcws  : gRPC-Web over WebSocket (@improbable-eng/grpc-web WebSocket transport, Node global WebSocket), target http://host:port
// One client/channel/transport per process, reused for all calls.
import { execSync } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";
const here = path.dirname(fileURLToPath(import.meta.url));
const [mode, server, target, pkgDir] = process.argv.slice(2);
const N = +(process.env.N || 1000), WARM = +(process.env.WARM || 50);
let call, port;
if (mode === "graft") {
  const mod = await import(path.join(pkgDir, "index.js"));
  mod.GraftConfig.host = target;
  mod.GraftConfig.stateless = true;
  call = process.env.GRAFT_ARRAY ? (a, b) => mod.Calc.add([a, b]) : (a, b) => mod.Calc.add(a, b);
  port = new URL(target).port;
} else if (mode === "grpc") {
  const grpc = (await import("@grpc/grpc-js")).default;
  const loader = (await import("@grpc/proto-loader")).default;
  const def = loader.loadSync(path.join(here, "../../proto/bench.proto"), { keepCase: true, defaults: true });
  const bench = grpc.loadPackageDefinition(def).bench;
  const client = new bench.Calc(target, grpc.credentials.createInsecure());
  call = (a, b) => new Promise((res, rej) => client.Add({ a, b }, (e, r) => e ? rej(e) : res(r.result)));
  port = target.split(":").pop();
} else if (mode === "grpcweb") {
  const { createClient } = await import("@connectrpc/connect");
  const { createGrpcWebTransport } = await import("@connectrpc/connect-node");
  const { Calc } = await import("./gen/bench_pb.js");
  const client = createClient(Calc, createGrpcWebTransport({ baseUrl: target, httpVersion: "1.1" }));
  call = async (a, b) => (await client.add({ a, b })).result;
  port = new URL(target).port;
} else if (mode === "grpcws") {
  const gw = await import("@improbable-eng/grpc-web"); const grpc = gw.grpc ?? gw.default.grpc;
  const { create, toBinary, fromBinary } = await import("@bufbuild/protobuf");
  const { AddRequestSchema, AddReplySchema } = await import("./gen/bench_pb.js");
  // MethodDefinition as ts-protoc-gen would generate it, backed by @bufbuild/protobuf messages
  const wrapReq = m => ({ serializeBinary: () => toBinary(AddRequestSchema, m), toObject: () => m });
  const Add = { methodName: "Add", service: { serviceName: "bench.Calc" }, requestStream: false, responseStream: false,
    requestType: { deserializeBinary: b => wrapReq(fromBinary(AddRequestSchema, b)) },
    responseType: { deserializeBinary: b => { const m = fromBinary(AddReplySchema, b); return { ...m, toObject: () => m }; } } };
  const transport = grpc.WebsocketTransport();
  call = (a, b) => new Promise((res, rej) => grpc.unary(Add, { request: wrapReq(create(AddRequestSchema, { a, b })), host: target, transport,
    onEnd: r => r.status === grpc.Code.OK ? res(r.message.result) : rej(new Error(`grpc status ${r.status} ${r.statusMessage}`)) }));
  port = new URL(target).port;
} else throw new Error("unknown mode " + mode);
const now = () => process.hrtime.bigint();
let t = now();
let v = await call(1, 2);
const firstMs = Number(now() - t) / 1e6;
if (Number(v) !== 3) throw new Error("bad first result " + v);
for (let i = 0; i < WARM; i++) await call(i, 1);
t = now();
for (let i = 0; i < N; i++) { v = await call(i, 1); if (Number(v) !== i + 1) throw new Error(`bad result ${v} for ${i}`); }
const totalMs = Number(now() - t) / 1e6;
let conns = -1;
try { conns = execSync(`ss -tnpH state established dst :${port}`).toString().split("\n").filter(l => l.includes(`pid=${process.pid},`)).length; } catch {}
console.log(JSON.stringify({ caller: "node", server, mode, pid: process.pid, n: N, firstMs: +firstMs.toFixed(3), totalMs: +totalMs.toFixed(3), avgUs: +(totalMs * 1000 / N).toFixed(1), conns }));
process.exit(0);
