using ContosoUniversity.DAL;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

var builder = WebApplication.CreateBuilder(args);

// Replaces Global.asax / App_Start/FilterConfig.cs: MVC with controllers and views.
builder.Services.AddControllersWithViews();

// Replaces the Application Insights Web SDK HTTP module.
builder.Services.AddApplicationInsightsTelemetry();

// EF6 SchoolContext on the connection string that Web.config used to supply through the LocalDB default connection factory.
// The EF6 code-based configuration (SchoolConfiguration) also registers the two DbCommand interceptors.
var connectionString = builder.Configuration.GetConnectionString("SchoolContext");
builder.Services.AddScoped(_ => new SchoolContext(connectionString));

var app = builder.Build();

// Replaces the global HandleErrorAttribute filter.
if (app.Environment.IsDevelopment())
{
    app.UseDeveloperExceptionPage();
}
else
{
    app.UseExceptionHandler("/Home/Error");
}

// Replaces App_Start/BundleConfig.cs: Content, Scripts and fonts are plain files under wwwroot.
app.UseStaticFiles();

app.UseRouting();

app.UseAuthorization();

// Replaces App_Start/RouteConfig.cs (same URLs: /Students, /Course, /Instructor ...).
app.MapControllerRoute(
    name: "Default",
    pattern: "{controller=Home}/{action=Index}/{id?}");

app.Run();
