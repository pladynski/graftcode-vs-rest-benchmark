// Usage: GrpcBench <mode> <server> <target>
//   graft   : Graftcode graft client; target ws://host:port/ws (WebSocket) or http://host:port/h2 (HTTP/2)
//   grpc    : native gRPC over HTTP/2 (Grpc.Net.Client, h2c), target http://host:port
//   grpcweb : gRPC-Web over HTTP/1.1 (Grpc.Net.Client.Web GrpcWebHandler, GrpcWebMode.GrpcWeb), target http://host:port
// One client/channel per process, reused for all calls.
using System.Diagnostics;
using System.Net;
using System.Text.Json;
using Grpc.Net.Client;
using Grpc.Net.Client.Web;

string mode = args[0], server = args[1], target = args[2];
int N = int.Parse(Environment.GetEnvironmentVariable("N") ?? "1000");
int WARM = int.Parse(Environment.GetEnvironmentVariable("WARM") ?? "50");

Func<int, int, Task<long>> call;
if (mode == "graft")
{
    switch (server)
    {
        case "java": graft.maven.benchjava.GraftConfig.Host = target; graft.maven.benchjava.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.maven.bench.Calc.Add(a, b)); break;
        case "netcore": graft.nuget.BenchNet.GraftConfig.Host = target; graft.nuget.BenchNet.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.nuget.BenchNet.Calc.Add(a, b)); break;
        case "python": graft.pypi.benchpy.GraftConfig.Host = target; graft.pypi.benchpy.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.pypi.benchpy.calc.Calc.Add(a, b)); break;
        case "node": graft.npm.benchnode.GraftConfig.Host = target; graft.npm.benchnode.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.npm.benchnode.Calc.Add(a, b)); break;
        case "ruby": graft.rubygems.calc.GraftConfig.Host = target; graft.rubygems.calc.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult(Convert.ToInt64(graft.rubygems.calc.Calc.Add(a, b))); break;
        case "php": // PHP module "phpv": BenchV\Calc::add(array $ab), same a+b work
            graft.packagist.benchphpv.GraftConfig.Host = target; graft.packagist.benchphpv.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult(Convert.ToInt64(graft.packagist.BenchV.Calc.Add(new object[] { a, b }))); break;
        default: throw new ArgumentException("no graft for " + server);
    }
}
else
{
    var options = mode == "grpcweb"
        ? new GrpcChannelOptions { HttpHandler = new GrpcWebHandler(GrpcWebMode.GrpcWeb, new HttpClientHandler()), HttpVersion = HttpVersion.Version11 }
        : new GrpcChannelOptions();
    var channel = GrpcChannel.ForAddress(target, options);
    var client = new BenchGrpc.Calc.CalcClient(channel);
    call = async (a, b) => (await client.AddAsync(new BenchGrpc.AddRequest { A = a, B = b })).Result;
}
var sw = Stopwatch.StartNew();
var v = await call(1, 2);
double firstMs = sw.Elapsed.TotalMilliseconds;
if (v != 3) throw new Exception("bad first result " + v);
for (int i = 0; i < WARM; i++) await call(i, 1);
sw.Restart();
for (int i = 0; i < N; i++) { v = await call(i, 1); if (v != i + 1) throw new Exception($"bad result {v} for {i}"); }
double totalMs = sw.Elapsed.TotalMilliseconds;
int pid = Environment.ProcessId, conns = -1;
try
{
    var port = new Uri(target).Port;
    var psi = new ProcessStartInfo("ss", $"-tnpH state established dst :{port}") { RedirectStandardOutput = true };
    using var p = Process.Start(psi)!; var o = p.StandardOutput.ReadToEnd(); p.WaitForExit();
    conns = o.Split('\n').Count(l => l.Contains($"pid={pid},"));
} catch { }
Console.WriteLine(JsonSerializer.Serialize(new { caller = "netcore", server, mode, pid, n = N, firstMs = Math.Round(firstMs, 3), totalMs = Math.Round(totalMs, 3), avgUs = Math.Round(totalMs * 1000 / N, 1), conns }));
Environment.Exit(0);
