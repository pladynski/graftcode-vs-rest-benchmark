// gRPC server (Node, @grpc/grpc-js), plaintext HTTP/2 (h2c): Calc.Add
const grpc = require("@grpc/grpc-js");
const loader = require("@grpc/proto-loader");
const path = require("node:path");
const def = loader.loadSync(path.join(__dirname, "../../proto/bench.proto"), { keepCase: true, defaults: true });
const bench = grpc.loadPackageDefinition(def).bench;
const server = new grpc.Server();
server.addService(bench.Calc.service, { Add: (call, cb) => cb(null, { result: call.request.a + call.request.b }) });
server.bindAsync(`127.0.0.1:${process.argv[2]}`, grpc.ServerCredentials.createInsecure(), (err) => {
  if (err) throw err; console.log("node gRPC on " + process.argv[2]);
});
