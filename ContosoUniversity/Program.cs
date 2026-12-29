using System;
using System.Data.Entity;
using ContosoUniversity.DAL;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

// EF6 code-based configuration (default connection factory, execution strategy and command
// interceptors) replaces the entityFramework section of Web.config and DbInterception.Add
// calls of Application_Start. It has to be set before the first context is used.
DbConfiguration.SetConfiguration(new SchoolConfiguration());

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllersWithViews();
// Telemetry is switched on only where a connection string is configured, as the old
// ApplicationInsights.config had no instrumentation key and sent nothing.
if (!string.IsNullOrWhiteSpace(builder.Configuration["ApplicationInsights:ConnectionString"])
    || !string.IsNullOrWhiteSpace(builder.Configuration["APPLICATIONINSIGHTS_CONNECTION_STRING"]))
{
    builder.Services.AddApplicationInsightsTelemetry();
}

// One SchoolContext per request, on the connection string of appsettings.json.
// The container disposes it at the end of the request.
builder.Services.AddScoped(sp =>
{
    var configuration = sp.GetRequiredService<IConfiguration>();
    var connectionString = configuration.GetConnectionString("SchoolContext");

    // Without a configured connection string the old convention applies (LocalDB default
    // connection factory of SchoolConfiguration, database ContosoUniversity.DAL.SchoolContext).
    return string.IsNullOrWhiteSpace(connectionString)
        ? new SchoolContext()
        : new SchoolContext(connectionString);
});

var app = builder.Build();

if (!app.Environment.IsDevelopment())
{
    // Replaces the global HandleErrorAttribute filter of FilterConfig.
    app.UseExceptionHandler("/Home/Error");
}

app.UseStaticFiles();
app.UseRouting();
app.UseAuthorization();

app.MapControllerRoute(
    name: "Default",
    pattern: "{controller=Home}/{action=Index}/{id?}");

app.Run();
