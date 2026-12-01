// Usage: node bench.mjs graft <server> <pkgDir> <wsUrl>   |   node bench.mjs rest <server> <baseUrl>
import { execSync } from "node:child_process";
import path from "node:path";
const [mode, server, a1, a2] = process.argv.slice(2);
const N = +(process.env.N || 1000), WARM = +(process.env.WARM || 50);
let call, port;
if (mode === "graft") {
  const mod = await import(path.join(a1, "index.js"));
  mod.GraftConfig.host = a2;          // one graft client per process, reused for all calls
  mod.GraftConfig.stateless = true;
  call = process.env.GRAFT_ARRAY ? (a, b) => mod.Calc.add([a, b]) : (a, b) => mod.Calc.add(a, b);  // GRAFT_ARRAY: PHP add(array $ab) shape
  port = new URL(a2).port;
} else if (mode === "resthttp") {
  // node:http with a keep-alive Agent limited to 1 socket (lower-level REST baseline)
  const http = await import("node:http");
  const agent = new http.Agent({ keepAlive: true, maxSockets: 1 });
  const u = new URL(a1 + "/add");
  call = (a, b) => new Promise((res, rej) => {
    const body = JSON.stringify({ a, b });
    const req = http.request({ host: u.hostname, port: u.port, path: u.pathname, method: "POST", agent,
      headers: { "content-type": "application/json", "content-length": Buffer.byteLength(body) } }, r => {
      let d = ""; r.setEncoding("utf8"); r.on("data", c => d += c); r.on("end", () => res(JSON.parse(d).result));
    });
    req.on("error", rej); req.end(body);
  });
  port = u.port;
} else {
  // global fetch (undici) keeps HTTP/1.1 connections alive by default
  const url = a1 + "/add";
  call = async (a, b) => {
    const r = await fetch(url, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ a, b }) });
    return (await r.json()).result;
  };
  port = new URL(a1).port;
}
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
