// gRPC server (ASP.NET Core, Grpc.AspNetCore on Kestrel), plaintext HTTP/2 (h2c): Calc.Add
using BenchGrpc;
using Grpc.Core;
using Microsoft.AspNetCore.Server.Kestrel.Core;

var port = int.Parse(args[0]);
var builder = WebApplication.CreateBuilder();
builder.Logging.ClearProviders();
builder.WebHost.ConfigureKestrel(k => k.ListenLocalhost(port, o => o.Protocols = HttpProtocols.Http2));
builder.Services.AddGrpc();
var app = builder.Build();
app.MapGrpcService<CalcService>();
Console.WriteLine($"netcore gRPC on {port}");
app.Run();

class CalcService : Calc.CalcBase
{
    public override Task<AddReply> Add(AddRequest r, ServerCallContext ctx) => Task.FromResult(new AddReply { Result = r.A + r.B });
}
