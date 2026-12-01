// Minimal node:http server (keep-alive): POST /add {"a":1,"b":2} -> {"result":3}
const http = require("node:http");
const add = (a, b) => a + b;
const server = http.createServer((req, res) => {
  let body = "";
  req.on("data", c => body += c);
  req.on("end", () => {
    const { a, b } = JSON.parse(body);
    const out = JSON.stringify({ result: add(a, b) });
    res.writeHead(200, { "content-type": "application/json", "content-length": Buffer.byteLength(out) });
    res.end(out);
  });
});
server.keepAliveTimeout = 60000;
server.listen(+process.argv[2], () => console.log("node REST on " + process.argv[2]));
