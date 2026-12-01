// Usage: Bench graft <server> <wsUrl>  |  Bench rest <server> <baseUrl>
using System.Diagnostics;
using System.Net.Http.Json;
using System.Text.Json;

string mode = args[0], server = args[1], url = args[2];
int N = int.Parse(Environment.GetEnvironmentVariable("N") ?? "1000");
int WARM = int.Parse(Environment.GetEnvironmentVariable("WARM") ?? "50");

Func<int, int, Task<long>> call;
if (mode == "graft")
{
    // one graft client per process, reused for all calls (static config, stateless)
    switch (server)
    {
        case "java": graft.maven.benchjava.GraftConfig.Host = url; graft.maven.benchjava.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.maven.bench.Calc.Add(a, b)); break;
        case "netcore": graft.nuget.BenchNet.GraftConfig.Host = url; graft.nuget.BenchNet.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.nuget.BenchNet.Calc.Add(a, b)); break;
        case "python": graft.pypi.benchpy.GraftConfig.Host = url; graft.pypi.benchpy.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.pypi.benchpy.calc.Calc.Add(a, b)); break;
        case "node": graft.npm.benchnode.GraftConfig.Host = url; graft.npm.benchnode.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult((long)graft.npm.benchnode.Calc.Add(a, b)); break;
        case "ruby": graft.rubygems.calc.GraftConfig.Host = url; graft.rubygems.calc.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult(Convert.ToInt64(graft.rubygems.calc.Calc.Add(a, b))); break;
        case "php": // PHP module "phpv": BenchV\Calc::add(array $ab), same a+b work
            graft.packagist.benchphpv.GraftConfig.Host = url; graft.packagist.benchphpv.GraftConfig.Stateless = true;
            call = (a, b) => Task.FromResult(Convert.ToInt64(graft.packagist.BenchV.Calc.Add(new object[] { a, b }))); break;
        default: throw new ArgumentException("no graft for " + server);
    }
}
else
{
    // single HttpClient = pooled keep-alive HTTP/1.1 connection
    var http = new HttpClient(new SocketsHttpHandler { PooledConnectionLifetime = TimeSpan.FromMinutes(10) }) { BaseAddress = new Uri(url) };
    call = async (a, b) =>
    {
        using var r = await http.PostAsJsonAsync("/add", new { a, b });
        using var doc = JsonDocument.Parse(await r.Content.ReadAsStreamAsync());
        return doc.RootElement.GetProperty("result").GetInt64();
    };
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
    var psi = new ProcessStartInfo("ss", $"-tnpH state established dst :{new Uri(url).Port}") { RedirectStandardOutput = true };
    using var p = Process.Start(psi)!; var o = p.StandardOutput.ReadToEnd(); p.WaitForExit();
    conns = o.Split('\n').Count(l => l.Contains($"pid={pid},"));
} catch { }
Console.WriteLine(JsonSerializer.Serialize(new { caller = "netcore", server, mode, pid, n = N, firstMs = Math.Round(firstMs, 3), totalMs = Math.Round(totalMs, 3), avgUs = Math.Round(totalMs * 1000 / N, 1), conns }));
Environment.Exit(0);
