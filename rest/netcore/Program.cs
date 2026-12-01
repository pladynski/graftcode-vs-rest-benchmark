// ASP.NET Core minimal API (Kestrel): POST /add {"a":1,"b":2} -> {"result":3}
var builder = WebApplication.CreateBuilder(args);
builder.Logging.ClearProviders();
var app = builder.Build();
app.MapPost("/add", (AddIn req) => new { result = req.a + req.b });
app.Run($"http://localhost:{args[0]}");
record AddIn(int a, int b);
