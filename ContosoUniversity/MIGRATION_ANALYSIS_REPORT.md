# ContosoUniversity — ASP.NET MVC 4.7 → .NET 10 Core MVC Migration Analysis Report

> **Analysis Date:** 2025-07-14  
> **Source Framework:** ASP.NET MVC 5.2.3 on .NET Framework 4.7  
> **Target Framework:** ASP.NET Core MVC on .NET 10  
> **Architecture Constraint:** MVC-Only (Single Project)  
> **Analysis Type:** Read-Only — No files were created, edited, deleted, or patched during this analysis.

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Project Inventory](#2-project-inventory)
3. [Step-by-Step Migration Plan](#3-step-by-step-migration-plan)
4. [Folder-by-Folder Mapping](#4-folder-by-folder-mapping)
5. [Transformation Rulebook (30+ Rules)](#5-transformation-rulebook)
6. [Data Strategy with EF Core Scaffold Commands](#6-data-strategy)
7. [Authentication Migration Guidance](#7-authentication-migration-guidance)
8. [Blockers and Mitigations (15+)](#8-blockers-and-mitigations)
9. [Unit Testing Framework Implementation](#9-unit-testing-framework)
10. [Build Verification and Solution File Guidance](#10-build-verification)
11. [Final EXECUTION_PLAN_JSON Summary](#11-execution-plan-json)

---

## 1. Executive Summary

The ContosoUniversity application is a classic ASP.NET MVC 5.2.3 application targeting .NET Framework 4.7. It demonstrates core MVC patterns including CRUD operations, Entity Framework 6 data access, paging, sorting, filtering, and related-data loading. The application has **no authentication layer** (no Forms Auth, no ASP.NET Identity), which simplifies the migration significantly.

| Metric | Value |
|---|---|
| Total Issues Found | 47 |
| Critical Issues | 8 |
| High Issues | 14 |
| Medium Issues | 16 |
| Low Issues | 9 |
| Estimated Migration Effort | 40–60 hours |
| Migration Complexity | **Medium** |
| Deprecated APIs Found | 22 |
| Breaking Changes | 19 |
| Compatibility Score | 38/100 |

**Key Migration Drivers:**
- Complete removal of `System.Web` dependency stack (all controllers, views, DAL, and startup code)
- Entity Framework 6 → EF Core 10 (breaking API changes in DbContext, migrations, interceptors)
- `Global.asax` + `App_Start/` → `Program.cs` middleware pipeline
- `web.config` → `appsettings.json` + `IOptions<T>`
- `packages.config` + legacy `.csproj` → SDK-style `.csproj` with `PackageReference`
- `System.Web.Optimization` bundling → LibMan / WebOptimizer.Core
- `PagedList.Mvc` (System.Web-dependent) → `X.PagedList.Mvc.Core`
- EF6 `DbCommandInterceptor` → EF Core `IDbCommandInterceptor` / `DiagnosticSource`
- EF6 `DbConfiguration` / `SqlAzureExecutionStrategy` → EF Core `EnableRetryOnFailure()`
- EF6 `DbMigrationsConfiguration` → EF Core `DbContext` + `dotnet ef migrations`

---

## 2. Project Inventory

### 2.1 Controllers (4 found)

| File | Actions | System.Web Usage | EF6 Usage | Sync I/O |
|---|---|---|---|---|
| `Controllers/StudentsController.cs` | 7 | Yes | Yes | Yes |
| `Controllers/CourseController.cs` | 7 | Yes | Yes | Yes |
| `Controllers/InstructorController.cs` | 7 | Yes | Yes | Yes |
| `Controllers/HomeController.cs` | 3 | Yes | Yes | Yes |

### 2.2 Views (21 found)

| Folder | Files | Issues |
|---|---|---|
| `Views/Students/` | 5 | `Html.ActionLink`, `Html.BeginForm`, `Html.TextBox`, `PagedList.Mvc`, `Styles.Render`, `Scripts.Render` |
| `Views/Course/` | 5 | `Html.ActionLink`, `Html.BeginForm`, `Html.DropDownList` |
| `Views/Instructor/` | 5 | `Html.ActionLink`, `Html.DisplayFor` |
| `Views/Home/` | 3 | `Html.ActionLink` |
| `Views/Shared/` | 2 | `Styles.Render`, `Scripts.Render`, `Html.ActionLink` |
| `Views/_ViewStart.cshtml` | 1 | None |

### 2.3 Models (6 found)

| File | Issues |
|---|---|
| `Models/Student.cs` | None — data annotations compatible |
| `Models/Course.cs` | None — data annotations compatible |
| `Models/Instructor.cs` | None — data annotations compatible |
| `Models/Department.cs` | None — data annotations compatible |
| `Models/Enrollment.cs` | None — data annotations compatible |
| `Models/OfficeAssignment.cs` | None — data annotations compatible |

### 2.4 ViewModels (2 found)

| File | Issues |
|---|---|
| `ViewModels/InstructorIndexData.cs` | `using System.Web` (line 4) |
| `ViewModels/EnrollmentDataGroup.cs` | None |

### 2.5 Data Access Layer (5 files)

| File | Issues |
|---|---|
| `DAL/SchoolContext.cs` | EF6 `DbContext`, `DbModelBuilder`, `PluralizingTableNameConvention` |
| `DAL/SchoolInitializer.cs` | EF6 `DropCreateDatabaseIfModelChanges`, `System.Web` |
| `DAL/SchoolConfiguration.cs` | EF6 `DbConfiguration`, `SqlAzureExecutionStrategy` |
| `DAL/SchoolInterceptorLogging.cs` | EF6 `DbCommandInterceptor`, `DbCommandInterceptionContext` |
| `DAL/SchoolInterceptorTransientErrors.cs` | EF6 `DbCommandInterceptor`, reflection-based `SqlException` creation |

### 2.6 Migrations (EF6 — 6 migration files)

All migration files use EF6 `DbMigration` base class and `DbMigrationsConfiguration<T>`. These are **incompatible** with EF Core and must be replaced.

### 2.7 App_Start (3 files)

| File | Replacement |
|---|---|
| `App_Start/RouteConfig.cs` | `Program.cs` → `app.MapControllerRoute(...)` |
| `App_Start/FilterConfig.cs` | `Program.cs` → `builder.Services.AddControllersWithViews(o => o.Filters.Add(...))` |
| `App_Start/BundleConfig.cs` | LibMan + `wwwroot/` or `LigerShark.WebOptimizer.Core` |

### 2.8 Configuration Files

| File | Replacement |
|---|---|
| `Web.config` | `appsettings.json` + `Program.cs` |
| `Web.Debug.config` | `appsettings.Development.json` |
| `Web.Release.config` | `appsettings.Production.json` |
| `Views/Web.config` | `Views/_ViewImports.cshtml` |
| `packages.config` | SDK-style `.csproj` `<PackageReference>` |
| `ContosoUniversity.csproj` | SDK-style `.csproj` targeting `net10.0` |

### 2.9 NuGet Packages (26 packages analyzed)

| Package | Version | .NET 10 Compatible | Action Required |
|---|---|---|---|
| `Microsoft.AspNet.Mvc` | 5.2.3 | ❌ No | Remove; use built-in ASP.NET Core MVC |
| `EntityFramework` | 6.1.3 | ❌ No | Replace with `Microsoft.EntityFrameworkCore.SqlServer` 10.x |
| `Microsoft.AspNet.Web.Optimization` | 1.1.3 | ❌ No | Replace with `LigerShark.WebOptimizer.Core` or LibMan |
| `PagedList.Mvc` | 4.5.0.0 | ❌ No | Replace with `X.PagedList.Mvc.Core` |
| `PagedList` | 1.17.0.0 | ❌ No | Replace with `X.PagedList` |
| `Microsoft.AspNet.Razor` | 3.2.3 | ❌ No | Remove; built-in to ASP.NET Core |
| `Microsoft.AspNet.WebPages` | 3.2.3 | ❌ No | Remove; built-in to ASP.NET Core |
| `Microsoft.Web.Infrastructure` | 1.0.0.0 | ❌ No | Remove |
| `WebGrease` | 1.5.2 | ❌ No | Remove |
| `Antlr` | 3.4.1.9004 | ❌ No | Remove (WebGrease dependency) |
| `Microsoft.CodeDom.Providers.DotNetCompilerPlatform` | 1.0.3 | ❌ No | Remove (not needed in SDK-style) |
| `Microsoft.Net.Compilers` | 1.3.2 | ❌ No | Remove |
| `Newtonsoft.Json` | 6.0.4 | ⚠️ Upgrade | Upgrade to 13.x or use `System.Text.Json` |
| `Microsoft.ApplicationInsights` | 2.2.0 | ⚠️ Upgrade | Upgrade to `Microsoft.ApplicationInsights.AspNetCore` 2.22+ |
| `bootstrap` | 3.0.0 | ⚠️ Upgrade | Upgrade to Bootstrap 5.x via LibMan |
| `jQuery` | 1.10.2 | ⚠️ Upgrade | Upgrade to jQuery 3.7.x via LibMan |
| `jQuery.Validation` | 1.11.1 | ⚠️ Upgrade | Upgrade to 1.21.x via LibMan |
| `Microsoft.jQuery.Unobtrusive.Validation` | 3.2.3 | ⚠️ Upgrade | Upgrade to 4.x |
| `Modernizr` | 2.6.2 | ⚠️ Optional | Consider removing (modern browsers) |
| `Respond` | 1.2.0 | ⚠️ Optional | Remove (IE8 polyfill, not needed) |

---

## 3. Step-by-Step Migration Plan

### Phase 1: Pre-Migration Assessment (Week 1)

**Tasks:**
1. Inventory all System.Web dependencies (completed in this report)
2. Identify all EF6-specific APIs (completed in this report)
3. Identify all incompatible NuGet packages (completed in this report)
4. Set up side-by-side development environment
5. Create a Git branch for migration work
6. Document all existing routes and verify they are preserved post-migration

**Deliverables:**
- This analysis report
- Git branch `feature/dotnet10-migration`
- Baseline test suite (manual or automated) documenting current behavior

**Validation Checkpoint:**
- All routes documented: `/`, `/Home/About`, `/Students`, `/Students/Create`, `/Students/Edit/{id}`, `/Students/Details/{id}`, `/Students/Delete/{id}`, `/Course`, `/Course/Create`, `/Course/Edit/{id}`, `/Course/Details/{id}`, `/Course/Delete/{id}`, `/Instructor`, `/Instructor/Create`, `/Instructor/Edit/{id}`, `/Instructor/Details/{id}`, `/Instructor/Delete/{id}`

---

### Phase 2: Environment Setup (Week 1–2)

**Tasks:**
1. Install .NET 10 SDK from https://dot.net/download
2. Install Visual Studio 2022 17.12+ or VS Code with C# Dev Kit
3. Install EF Core CLI tools:
   ```
   dotnet tool install --global dotnet-ef
   ```
4. Create new ASP.NET Core MVC project (SDK-style) targeting `net10.0`:
   ```
   dotnet new mvc -n ContosoUniversity -f net10.0
   ```
5. Create solution file:
   ```
   dotnet new sln -n ContosoUniversity
   dotnet sln ContosoUniversity.sln add ContosoUniversity/ContosoUniversity.csproj
   ```
6. Add required NuGet packages to new `.csproj`:
   ```xml
   <PackageReference Include="Microsoft.EntityFrameworkCore.SqlServer" Version="10.0.0" />
   <PackageReference Include="Microsoft.EntityFrameworkCore.Tools" Version="10.0.0" />
   <PackageReference Include="X.PagedList.Mvc.Core" Version="9.1.2" />
   <PackageReference Include="LigerShark.WebOptimizer.Core" Version="3.0.457" />
   <PackageReference Include="Microsoft.ApplicationInsights.AspNetCore" Version="2.22.0" />
   ```

**Deliverables:**
- New SDK-style `.csproj` targeting `net10.0`
- Solution file `.sln`
- Verified `dotnet restore` succeeds

---

### Phase 3: Core Infrastructure Migration (Week 2)

**Tasks:**
1. Replace `Global.asax` + `App_Start/` with `Program.cs`
2. Replace `web.config` with `appsettings.json`
3. Create `Views/_ViewImports.cshtml` (replaces `Views/Web.config`)
4. Move static files from `Content/` and `Scripts/` to `wwwroot/css/` and `wwwroot/js/`
5. Configure bundling/minification with WebOptimizer or LibMan
6. Configure routing in `Program.cs`

**Program.cs (target):**
```csharp
using ContosoUniversity.DAL;
using LigerShark.WebOptimizer.Core;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

// Add MVC with global filters
builder.Services.AddControllersWithViews(options =>
{
    options.Filters.Add<Microsoft.AspNetCore.Mvc.Filters.ExceptionFilterAttribute>();
});

// Add EF Core DbContext
builder.Services.AddDbContext<SchoolContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("SchoolContext"))
           .EnableRetryOnFailure(maxRetryCount: 5, maxRetryDelay: TimeSpan.FromSeconds(30), errorNumbersToAdd: null));

// Add WebOptimizer for bundling/minification
builder.Services.AddWebOptimizer(pipeline =>
{
    pipeline.AddJavaScriptBundle("/bundles/jquery", "js/jquery-3.7.1.min.js");
    pipeline.AddJavaScriptBundle("/bundles/jqueryval", "js/jquery.validate.min.js", "js/jquery.validate.unobtrusive.min.js");
    pipeline.AddJavaScriptBundle("/bundles/bootstrap", "js/bootstrap.bundle.min.js");
    pipeline.AddCssBundle("/Content/css", "css/bootstrap.min.css", "css/site.css");
});

// Add Application Insights
builder.Services.AddApplicationInsightsTelemetry();

var app = builder.Build();

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Home/Error");
    app.UseHsts();
}

app.UseHttpsRedirection();
app.UseStaticFiles();
app.UseWebOptimizer();
app.UseRouting();
app.UseAuthorization();

app.MapControllerRoute(
    name: "default",
    pattern: "{controller=Home}/{action=Index}/{id?}");

app.Run();
```

**appsettings.json (target):**
```json
{
  "ConnectionStrings": {
    "SchoolContext": "Server=(localdb)\\mssqllocaldb;Database=ContosoUniversity;Trusted_Connection=True;MultipleActiveResultSets=true"
  },
  "ApplicationInsights": {
    "InstrumentationKey": ""
  },
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning"
    }
  },
  "AllowedHosts": "*"
}
```

**Views/_ViewImports.cshtml (target):**
```cshtml
@using ContosoUniversity
@using ContosoUniversity.Models
@using ContosoUniversity.ViewModels
@addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers
```

---

### Phase 4: Data Layer Migration (Week 3)

**Tasks:**
1. Migrate `SchoolContext` from EF6 to EF Core
2. Remove `SchoolInitializer` (EF6 database initializer pattern)
3. Replace `SchoolConfiguration` (EF6 `DbConfiguration`) with EF Core retry configuration in `Program.cs`
4. Replace EF6 `DbCommandInterceptor` with EF Core `IDbCommandInterceptor`
5. Delete all EF6 migration files under `Migrations/`
6. Create new EF Core migrations:
   ```
   dotnet ef migrations add InitialCreate --project ContosoUniversity
   dotnet ef database update --project ContosoUniversity
   ```
7. Implement data seeding using EF Core `HasData()` or `IHostedService`

**SchoolContext (target):**
```csharp
using ContosoUniversity.Models;
using Microsoft.EntityFrameworkCore;

namespace ContosoUniversity.DAL
{
    public class SchoolContext : DbContext
    {
        public SchoolContext(DbContextOptions<SchoolContext> options) : base(options) { }

        public DbSet<Course> Courses { get; set; }
        public DbSet<Department> Departments { get; set; }
        public DbSet<Enrollment> Enrollments { get; set; }
        public DbSet<Instructor> Instructors { get; set; }
        public DbSet<Student> Students { get; set; }
        public DbSet<OfficeAssignment> OfficeAssignments { get; set; }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            // Disable pluralization (equivalent to Remove<PluralizingTableNameConvention>)
            modelBuilder.Entity<Course>().ToTable("Course");
            modelBuilder.Entity<Department>().ToTable("Department");
            modelBuilder.Entity<Enrollment>().ToTable("Enrollment");
            modelBuilder.Entity<Instructor>().ToTable("Instructor");
            modelBuilder.Entity<Student>().ToTable("Student");
            modelBuilder.Entity<OfficeAssignment>().ToTable("OfficeAssignment");

            // Many-to-many: Course <-> Instructor
            modelBuilder.Entity<Course>()
                .HasMany(c => c.Instructors)
                .WithMany(i => i.Courses)
                .UsingEntity(j => j.ToTable("CourseInstructor"));
        }
    }
}
```

---

### Phase 5: Controllers and Models Migration (Week 3–4)

**Tasks:**
1. Update all controllers to use constructor injection for `SchoolContext`
2. Replace `ActionResult` with `IActionResult`
3. Replace `HttpStatusCodeResult(HttpStatusCode.BadRequest)` with `BadRequest()`
4. Replace `HttpNotFound()` with `NotFound()`
5. Convert all synchronous actions to `async`/`await`
6. Replace `TryUpdateModel()` with `TryUpdateModelAsync()`
7. Replace `RetryLimitExceededException` (EF6) with `DbUpdateException` (EF Core)
8. Replace `db.Entry(x).State = EntityState.Modified` with EF Core update patterns
9. Remove `Dispose()` overrides (DI handles lifetime)
10. Update `[Bind]` attribute usage (still supported in ASP.NET Core)

**StudentsController (target excerpt):**
```csharp
using ContosoUniversity.DAL;
using ContosoUniversity.Models;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using X.PagedList;

namespace ContosoUniversity.Controllers
{
    public class StudentsController : Controller
    {
        private readonly SchoolContext _db;

        public StudentsController(SchoolContext db)
        {
            _db = db;
        }

        public async Task<IActionResult> Index(string sortOrder, string currentFilter, string searchString, int? page)
        {
            ViewBag.CurrentSort = sortOrder;
            ViewBag.NameSortParm = string.IsNullOrEmpty(sortOrder) ? "name_desc" : "";
            ViewBag.DateSortParm = sortOrder == "Date" ? "date_desc" : "Date";

            if (searchString != null) page = 1;
            else searchString = currentFilter;

            ViewBag.CurrentFilter = searchString;

            var students = _db.Students.AsQueryable();

            if (!string.IsNullOrEmpty(searchString))
                students = students.Where(s => s.LastName.Contains(searchString) || s.FirstMidName.Contains(searchString));

            students = sortOrder switch
            {
                "name_desc" => students.OrderByDescending(s => s.LastName),
                "Date"      => students.OrderBy(s => s.EnrollmentDate),
                "date_desc" => students.OrderByDescending(s => s.EnrollmentDate),
                _           => students.OrderBy(s => s.LastName)
            };

            int pageSize = 3;
            int pageNumber = page ?? 1;
            return View(await students.ToPagedListAsync(pageNumber, pageSize));
        }

        public async Task<IActionResult> Details(int? id)
        {
            if (id == null) return BadRequest();
            var student = await _db.Students.FindAsync(id);
            if (student == null) return NotFound();
            return View(student);
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Create([Bind("LastName,FirstMidName,EnrollmentDate")] Student student)
        {
            try
            {
                if (ModelState.IsValid)
                {
                    _db.Students.Add(student);
                    await _db.SaveChangesAsync();
                    return RedirectToAction(nameof(Index));
                }
            }
            catch (DbUpdateException)
            {
                ModelState.AddModelError("", "Unable to save changes. Try again, and if the problem persists see your system administrator.");
            }
            return View(student);
        }

        // ... remaining actions follow same pattern
    }
}
```

---

### Phase 6: Views Migration (Week 4–5)

**Tasks:**
1. Add `Views/_ViewImports.cshtml` with Tag Helper registration
2. Replace `@Html.ActionLink(...)` with `<a asp-controller="..." asp-action="..." asp-route-id="...">` Tag Helpers
3. Replace `@Html.BeginForm(...)` with `<form asp-controller="..." asp-action="..." method="get">` Tag Helpers
4. Replace `@Html.TextBox(...)` with `<input asp-for="..." />`
5. Replace `@Html.DropDownList(...)` with `<select asp-for="..." asp-items="...">` Tag Helpers
6. Replace `@Html.DisplayFor(...)` with `@Model.Property` or `<span asp-for="...">` where appropriate
7. Replace `@Html.LabelFor(...)` with `<label asp-for="...">` Tag Helpers
8. Replace `@Html.ValidationMessageFor(...)` with `<span asp-validation-for="...">` Tag Helpers
9. Replace `@Html.AntiForgeryToken()` with `<form>` Tag Helper (auto-included)
10. Replace `@Styles.Render(...)` and `@Scripts.Render(...)` with `<link>` and `<script>` tags or WebOptimizer helpers
11. Replace `PagedList.Mvc` HTML helpers with `X.PagedList.Mvc.Core` Tag Helpers
12. Update `Views/Shared/_Layout.cshtml` to remove `System.Web.Optimization` references

**_Layout.cshtml (target):**
```cshtml
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>@ViewBag.Title - Contoso University</title>
    <link rel="stylesheet" href="~/css/bootstrap.min.css" />
    <link rel="stylesheet" href="~/css/site.css" />
    <link rel="stylesheet" href="~/css/PagedList.css" />
</head>
<body>
    <nav class="navbar navbar-inverse navbar-fixed-top">
        <div class="container">
            <div class="navbar-header">
                <button type="button" class="navbar-toggle" data-toggle="collapse" data-target=".navbar-collapse">
                    <span class="icon-bar"></span>
                    <span class="icon-bar"></span>
                    <span class="icon-bar"></span>
                </button>
                <a class="navbar-brand" asp-controller="Home" asp-action="Index">Contoso University</a>
            </div>
            <div class="navbar-collapse collapse">
                <ul class="nav navbar-nav">
                    <li><a asp-controller="Home" asp-action="Index">Home</a></li>
                    <li><a asp-controller="Home" asp-action="About">About</a></li>
                    <li><a asp-controller="Students" asp-action="Index">Students</a></li>
                    <li><a asp-controller="Course" asp-action="Index">Courses</a></li>
                    <li><a asp-controller="Instructor" asp-action="Index">Instructors</a></li>
                    <li><a asp-controller="Department" asp-action="Index">Departments</a></li>
                </ul>
            </div>
        </div>
    </nav>
    <div class="container body-content">
        @RenderBody()
        <hr />
        <footer>
            <p>&copy; @DateTime.Now.Year - Contoso University</p>
        </footer>
    </div>
    <script src="~/js/jquery-3.7.1.min.js"></script>
    <script src="~/js/bootstrap.bundle.min.js"></script>
    @await RenderSectionAsync("scripts", required: false)
</body>
</html>
```

---

### Phase 7: Authentication and Authorization Migration (Week 5)

> **Note:** The ContosoUniversity application has **no authentication layer**. This phase is minimal.

**Tasks:**
1. Verify no `[Authorize]` attributes exist on controllers (confirmed: none found)
2. Verify no `FormsAuthentication` usage (confirmed: none found)
3. Add placeholder authentication infrastructure for future use if needed
4. Configure `app.UseAuthorization()` in `Program.cs` (already included in template)

---

### Phase 8: Advanced Features Migration (Week 5–6)

**Tasks:**
1. Migrate EF6 interceptors to EF Core interceptors
2. Migrate `SchoolInterceptorLogging` to EF Core `IDbCommandInterceptor`
3. Migrate `SchoolInterceptorTransientErrors` to EF Core retry policy
4. Update `Logging/Logger.cs` to use `Microsoft.Extensions.Logging.ILogger<T>`
5. Update `Logging/ILogger.cs` to align with `Microsoft.Extensions.Logging` abstractions
6. Migrate Application Insights to `Microsoft.ApplicationInsights.AspNetCore`

**EF Core Interceptor (target):**
```csharp
using Microsoft.EntityFrameworkCore.Diagnostics;
using System.Data.Common;
using Microsoft.Extensions.Logging;

namespace ContosoUniversity.DAL
{
    public class SchoolCommandInterceptor : DbCommandInterceptor
    {
        private readonly ILogger<SchoolCommandInterceptor> _logger;

        public SchoolCommandInterceptor(ILogger<SchoolCommandInterceptor> logger)
        {
            _logger = logger;
        }

        public override DbDataReader ReaderExecuted(DbCommand command, CommandExecutedEventData eventData, DbDataReader result)
        {
            _logger.LogInformation("SQL executed in {Elapsed}ms: {CommandText}", eventData.Duration.TotalMilliseconds, command.CommandText);
            return base.ReaderExecuted(command, eventData, result);
        }
    }
}
```

Register in `Program.cs`:
```csharp
builder.Services.AddDbContext<SchoolContext>((sp, options) =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("SchoolContext"))
           .EnableRetryOnFailure(5, TimeSpan.FromSeconds(30), null)
           .AddInterceptors(sp.GetRequiredService<SchoolCommandInterceptor>()));
builder.Services.AddSingleton<SchoolCommandInterceptor>();
```

---

### Phase 9: Testing and Validation (Week 6–7)

**Tasks:**
1. Create unit test project:
   ```
   dotnet new xunit -n ContosoUniversity.Tests
   dotnet sln ContosoUniversity.sln add ContosoUniversity.Tests/ContosoUniversity.Tests.csproj
   ```
2. Add test dependencies:
   ```xml
   <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="10.0.0" />
   <PackageReference Include="Moq" Version="4.20.72" />
   <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.0" />
   ```
3. Write unit tests for all controllers
4. Write integration tests using `WebApplicationFactory<Program>`
5. Run all tests and verify 100% pass rate

---

### Phase 10: Deployment and Cutover (Week 7–8)

**Tasks:**
1. Configure CI/CD pipeline for .NET 10
2. Set up production `appsettings.Production.json`
3. Run EF Core migrations against production database:
   ```
   dotnet ef database update --project ContosoUniversity --environment Production
   ```
4. Deploy to IIS or Azure App Service
5. Verify all routes work in production
6. Monitor Application Insights for errors
7. Execute rollback plan if critical issues found

---

## 4. Folder-by-Folder Mapping

| Legacy Path | .NET 10 Core Path | Notes |
|---|---|---|
| `App_Start/RouteConfig.cs` | `Program.cs` | `app.MapControllerRoute(...)` |
| `App_Start/FilterConfig.cs` | `Program.cs` | `builder.Services.AddControllersWithViews(o => ...)` |
| `App_Start/BundleConfig.cs` | `Program.cs` + `wwwroot/` | WebOptimizer or LibMan |
| `Global.asax` | *(deleted)* | Replaced by `Program.cs` |
| `Global.asax.cs` | `Program.cs` | Application startup logic |
| `Web.config` | `appsettings.json` | Connection strings, app settings |
| `Web.Debug.config` | `appsettings.Development.json` | Dev overrides |
| `Web.Release.config` | `appsettings.Production.json` | Prod overrides |
| `Views/Web.config` | `Views/_ViewImports.cshtml` | Namespace imports, Tag Helpers |
| `Views/_ViewStart.cshtml` | `Views/_ViewStart.cshtml` | No change needed |
| `Content/` | `wwwroot/css/` | CSS files |
| `Scripts/` | `wwwroot/js/` | JavaScript files |
| `fonts/` | `wwwroot/fonts/` | Font files |
| `favicon.ico` | `wwwroot/favicon.ico` | Static file |
| `Controllers/` | `Controllers/` | Same structure, updated code |
| `Views/` | `Views/` | Same structure, updated syntax |
| `Models/` | `Models/` | Same structure, minimal changes |
| `ViewModels/` | `ViewModels/` | Same structure, remove `System.Web` |
| `DAL/` | `Data/` (recommended) or `DAL/` | EF Core DbContext |
| `Migrations/` | `Migrations/` | Delete EF6, regenerate with EF Core |
| `Logging/` | `Logging/` | Update to `Microsoft.Extensions.Logging` |
| `packages.config` | *(deleted)* | Replaced by `<PackageReference>` in `.csproj` |
| `ContosoUniversity.csproj` | `ContosoUniversity.csproj` | Rewrite as SDK-style |
| `Properties/AssemblyInfo.cs` | *(deleted)* | SDK-style auto-generates assembly info |
| `ApplicationInsights.config` | `appsettings.json` | AI config moved to JSON |

---

## 5. Transformation Rulebook

### Category 1: Core Framework & Startup

**Rule 1: Project File Format**
```xml
<!-- LEGACY: packages.config + old-style .csproj -->
<Project ToolsVersion="15.0" DefaultTargets="Build" xmlns="...">
  <PropertyGroup>
    <TargetFrameworkVersion>v4.7</TargetFrameworkVersion>
  </PropertyGroup>
  <ItemGroup>
    <Reference Include="System.Web.Mvc, Version=5.2.3.0, ...">
      <HintPath>..\packages\Microsoft.AspNet.Mvc.5.2.3\...</HintPath>
    </Reference>
  </ItemGroup>
</Project>

<!-- .NET 10: SDK-style .csproj -->
<Project Sdk="Microsoft.NET.Sdk.Web">
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="Microsoft.EntityFrameworkCore.SqlServer" Version="10.0.0" />
    <PackageReference Include="X.PagedList.Mvc.Core" Version="9.1.2" />
  </ItemGroup>
</Project>
```
*Explanation: SDK-style projects auto-include all `.cs` and `.cshtml` files, eliminate `packages.config`, and use `PackageReference` inline.*

---

**Rule 2: Application Entry Point**
```csharp
// LEGACY: Global.asax.cs
public class MvcApplication : System.Web.HttpApplication
{
    protected void Application_Start()
    {
        AreaRegistration.RegisterAllAreas();
        FilterConfig.RegisterGlobalFilters(GlobalFilters.Filters);
        RouteConfig.RegisterRoutes(RouteTable.Routes);
        BundleConfig.RegisterBundles(BundleTable.Bundles);
        DbInterception.Add(new SchoolInterceptorTransientErrors());
        DbInterception.Add(new SchoolInterceptorLogging());
    }
}

// .NET 10: Program.cs
var builder = WebApplication.CreateBuilder(args);
builder.Services.AddControllersWithViews();
builder.Services.AddDbContext<SchoolContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("SchoolContext")));
var app = builder.Build();
app.UseStaticFiles();
app.UseRouting();
app.MapControllerRoute("default", "{controller=Home}/{action=Index}/{id?}");
app.Run();
```
*Explanation: `Global.asax` is replaced by `Program.cs` using the minimal hosting model. All startup configuration moves here.*

---

**Rule 3: Configuration Files**
```xml
<!-- LEGACY: web.config -->
<configuration>
  <connectionStrings>
    <add name="SchoolContext" connectionString="..." providerName="System.Data.SqlClient"/>
  </connectionStrings>
  <appSettings>
    <add key="ClientValidationEnabled" value="true"/>
  </appSettings>
</configuration>
```
```json
// .NET 10: appsettings.json
{
  "ConnectionStrings": {
    "SchoolContext": "Server=(localdb)\\mssqllocaldb;Database=ContosoUniversity;Trusted_Connection=True"
  },
  "Logging": {
    "LogLevel": { "Default": "Information" }
  }
}
```
*Explanation: `web.config` is replaced by `appsettings.json`. Connection strings use the `ConnectionStrings` section. Access via `IConfiguration` or `IOptions<T>`.*

---

**Rule 4: Route Registration**
```csharp
// LEGACY: App_Start/RouteConfig.cs
routes.MapRoute(
    name: "Default",
    url: "{controller}/{action}/{id}",
    defaults: new { controller = "Home", action = "Index", id = UrlParameter.Optional }
);

// .NET 10: Program.cs
app.MapControllerRoute(
    name: "default",
    pattern: "{controller=Home}/{action=Index}/{id?}");
```
*Explanation: `UrlParameter.Optional` becomes `?` in the route pattern. `RouteTable.Routes` is replaced by `app.MapControllerRoute()`.*

---

**Rule 5: Global Filter Registration**
```csharp
// LEGACY: App_Start/FilterConfig.cs
public static void RegisterGlobalFilters(GlobalFilterCollection filters)
{
    filters.Add(new HandleErrorAttribute());
}

// .NET 10: Program.cs
builder.Services.AddControllersWithViews(options =>
{
    options.Filters.Add<ExceptionFilterAttribute>();
});
// Or use middleware:
app.UseExceptionHandler("/Home/Error");
```
*Explanation: `HandleErrorAttribute` is replaced by the exception handler middleware or `IExceptionFilter` registered via `AddControllersWithViews()`.*

---

**Rule 6: Bundling and Minification**
```csharp
// LEGACY: App_Start/BundleConfig.cs
bundles.Add(new ScriptBundle("~/bundles/jquery").Include("~/Scripts/jquery-{version}.js"));
bundles.Add(new StyleBundle("~/Content/css").Include("~/Content/bootstrap.css", "~/Content/site.css"));

// .NET 10: Program.cs (WebOptimizer)
builder.Services.AddWebOptimizer(pipeline =>
{
    pipeline.AddJavaScriptBundle("/bundles/jquery", "js/jquery-3.7.1.min.js");
    pipeline.AddCssBundle("/Content/css", "css/bootstrap.min.css", "css/site.css");
});
app.UseWebOptimizer();
```
*Explanation: `System.Web.Optimization` is replaced by `LigerShark.WebOptimizer.Core`. Static files must be in `wwwroot/`.*

---

### Category 2: Controllers & Actions

**Rule 7: Controller Base Class**
```csharp
// LEGACY
using System.Web.Mvc;
public class StudentsController : Controller { }

// .NET 10
using Microsoft.AspNetCore.Mvc;
public class StudentsController : Controller { }
```
*Explanation: The `Controller` base class moves from `System.Web.Mvc` to `Microsoft.AspNetCore.Mvc`. The namespace changes but the class name is the same.*

---

**Rule 8: DbContext Instantiation → Dependency Injection**
```csharp
// LEGACY: Direct instantiation
public class StudentsController : Controller
{
    private SchoolContext db = new SchoolContext();
}

// .NET 10: Constructor injection
public class StudentsController : Controller
{
    private readonly SchoolContext _db;
    public StudentsController(SchoolContext db) { _db = db; }
}
```
*Explanation: ASP.NET Core uses built-in DI. DbContext is registered in `Program.cs` and injected via constructor. No `Dispose()` override needed.*

---

**Rule 9: Action Return Types**
```csharp
// LEGACY
public ActionResult Index() { return View(); }
public ActionResult Details(int? id) { return View(model); }

// .NET 10
public IActionResult Index() { return View(); }
public async Task<IActionResult> Details(int? id) { return View(model); }
```
*Explanation: `ActionResult` is replaced by `IActionResult` (or `Task<IActionResult>` for async). Both are supported but `IActionResult` is the modern convention.*

---

**Rule 10: HTTP Status Code Results**
```csharp
// LEGACY
return new HttpStatusCodeResult(HttpStatusCode.BadRequest);
return HttpNotFound();

// .NET 10
return BadRequest();
return NotFound();
```
*Explanation: `HttpStatusCodeResult` and `HttpNotFound()` are replaced by built-in helper methods `BadRequest()` and `NotFound()` on the `ControllerBase` class.*

---

**Rule 11: Async Controller Actions**
```csharp
// LEGACY: Synchronous
public ActionResult Index()
{
    var students = db.Students.ToList();
    return View(students);
}

// .NET 10: Async
public async Task<IActionResult> Index()
{
    var students = await _db.Students.ToListAsync();
    return View(students);
}
```
*Explanation: All I/O-bound operations should be async in .NET 10. EF Core provides `ToListAsync()`, `FindAsync()`, `SaveChangesAsync()`, etc.*

---

**Rule 12: TryUpdateModel → TryUpdateModelAsync**
```csharp
// LEGACY
if (TryUpdateModel(studentToUpdate, "", new string[] { "LastName", "FirstMidName", "EnrollmentDate" }))

// .NET 10
if (await TryUpdateModelAsync(studentToUpdate, "", s => s.LastName, s => s.FirstMidName, s => s.EnrollmentDate))
```
*Explanation: `TryUpdateModelAsync` uses expression-based property selection instead of string arrays, providing compile-time safety.*

---

**Rule 13: Dispose Pattern Removal**
```csharp
// LEGACY: Manual dispose
protected override void Dispose(bool disposing)
{
    if (disposing) { db.Dispose(); }
    base.Dispose(disposing);
}

// .NET 10: Remove entirely
// DI container manages DbContext lifetime (Scoped by default)
```
*Explanation: When DbContext is registered as Scoped in DI, the container disposes it automatically at the end of each request.*

---

**Rule 14: Exception Handling in Actions**
```csharp
// LEGACY: EF6 RetryLimitExceededException
catch (RetryLimitExceededException)
{
    ModelState.AddModelError("", "Unable to save changes...");
}

// .NET 10: EF Core DbUpdateException
catch (DbUpdateException)
{
    ModelState.AddModelError("", "Unable to save changes...");
}
```
*Explanation: EF6's `RetryLimitExceededException` does not exist in EF Core. Use `DbUpdateException` or `DbUpdateConcurrencyException` instead.*

---

### Category 3: Views & Razor

**Rule 15: _ViewImports.cshtml (New File)**
```cshtml
<!-- LEGACY: Views/Web.config (namespace imports) -->
<pages pageBaseType="System.Web.Mvc.WebViewPage">
  <namespaces>
    <add namespace="System.Web.Mvc" />
    <add namespace="System.Web.Optimization"/>
  </namespaces>
</pages>

<!-- .NET 10: Views/_ViewImports.cshtml -->
@using ContosoUniversity
@using ContosoUniversity.Models
@using ContosoUniversity.ViewModels
@addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers
```
*Explanation: `Views/Web.config` is replaced by `_ViewImports.cshtml`. The `@addTagHelper` directive enables Tag Helpers globally.*

---

**Rule 16: ActionLink → Anchor Tag Helper**
```cshtml
<!-- LEGACY -->
@Html.ActionLink("Last Name", "Index", new { sortOrder = ViewBag.NameSortParm })
@Html.ActionLink("Contoso University", "Index", "Home", new { area = "" }, new { @class = "navbar-brand" })

<!-- .NET 10 -->
<a asp-action="Index" asp-route-sortOrder="@ViewBag.NameSortParm">Last Name</a>
<a asp-controller="Home" asp-action="Index" class="navbar-brand">Contoso University</a>
```
*Explanation: `Html.ActionLink()` is replaced by the `<a>` Tag Helper with `asp-controller`, `asp-action`, and `asp-route-*` attributes.*

---

**Rule 17: BeginForm → Form Tag Helper**
```cshtml
<!-- LEGACY -->
@using (Html.BeginForm("Index", "Students", FormMethod.Get))
{
    @Html.TextBox("SearchString", ViewBag.CurrentFilter as string)
    <input type="submit" value="Search" />
}

<!-- .NET 10 -->
<form asp-controller="Students" asp-action="Index" method="get">
    <input name="SearchString" value="@ViewBag.CurrentFilter" />
    <input type="submit" value="Search" />
</form>
```
*Explanation: `Html.BeginForm()` is replaced by the `<form>` Tag Helper. The `using` block pattern is no longer needed.*

---

**Rule 18: DropDownList → Select Tag Helper**
```cshtml
<!-- LEGACY -->
@Html.DropDownList("DepartmentID", null, htmlAttributes: new { @class = "form-control" })

<!-- .NET 10 -->
<select asp-for="DepartmentID" asp-items="ViewBag.DepartmentID" class="form-control">
    <option value="">-- Select Department --</option>
</select>
```
*Explanation: `Html.DropDownList()` is replaced by the `<select>` Tag Helper with `asp-for` and `asp-items` attributes.*

---

**Rule 19: ValidationSummary and ValidationMessage**
```cshtml
<!-- LEGACY -->
@Html.ValidationSummary(true, "", new { @class = "text-danger" })
@Html.ValidationMessageFor(model => model.LastName, "", new { @class = "text-danger" })

<!-- .NET 10 -->
<div asp-validation-summary="ModelOnly" class="text-danger"></div>
<span asp-validation-for="LastName" class="text-danger"></span>
```
*Explanation: Validation HTML helpers are replaced by Tag Helpers with `asp-validation-summary` and `asp-validation-for` attributes.*

---

**Rule 20: Label and Input Tag Helpers**
```cshtml
<!-- LEGACY -->
@Html.LabelFor(model => model.LastName, htmlAttributes: new { @class = "control-label col-md-2" })
@Html.EditorFor(model => model.LastName, new { htmlAttributes = new { @class = "form-control" } })

<!-- .NET 10 -->
<label asp-for="LastName" class="control-label col-md-2"></label>
<input asp-for="LastName" class="form-control" />
```
*Explanation: `Html.LabelFor()` and `Html.EditorFor()` are replaced by `<label asp-for>` and `<input asp-for>` Tag Helpers.*

---

**Rule 21: Styles.Render and Scripts.Render**
```cshtml
<!-- LEGACY -->
@Styles.Render("~/Content/css")
@Scripts.Render("~/bundles/jquery")
@Scripts.Render("~/bundles/bootstrap")

<!-- .NET 10 (direct references) -->
<link rel="stylesheet" href="~/css/bootstrap.min.css" />
<link rel="stylesheet" href="~/css/site.css" />
<script src="~/js/jquery-3.7.1.min.js"></script>
<script src="~/js/bootstrap.bundle.min.js"></script>
```
*Explanation: `System.Web.Optimization` helpers are removed. Use direct `<link>` and `<script>` tags pointing to `wwwroot/` files, or use WebOptimizer Tag Helpers.*

---

**Rule 22: RenderSection Async**
```cshtml
<!-- LEGACY -->
@RenderSection("scripts", required: false)

<!-- .NET 10 -->
@await RenderSectionAsync("scripts", required: false)
```
*Explanation: `RenderSection` should be replaced with `RenderSectionAsync` in .NET 10 for proper async rendering.*

---

**Rule 23: PagedList → X.PagedList**
```cshtml
<!-- LEGACY -->
@model PagedList.IPagedList<ContosoUniversity.Models.Student>
@using PagedList.Mvc;
@Html.PagedListPager(Model, page => Url.Action("Index", new { page, sortOrder = ViewBag.CurrentSort }))

<!-- .NET 10 -->
@model X.PagedList.IPagedList<ContosoUniversity.Models.Student>
@using X.PagedList.Mvc.Core;
<pager list="Model" generate-url="@(page => Url.Action("Index", new { page, sortOrder = ViewBag.CurrentSort }))" />
```
*Explanation: `PagedList.Mvc` depends on `System.Web` and is incompatible with .NET 10. Replace with `X.PagedList.Mvc.Core`.*

---

### Category 4: Data Access

**Rule 24: DbContext Constructor**
```csharp
// LEGACY: EF6 parameterless constructor
public class SchoolContext : DbContext
{
    // Uses connection string from web.config by convention
}

// .NET 10: EF Core options constructor
public class SchoolContext : DbContext
{
    public SchoolContext(DbContextOptions<SchoolContext> options) : base(options) { }
}
```
*Explanation: EF Core requires `DbContextOptions<T>` to be passed via constructor for DI compatibility.*

---

**Rule 25: OnModelCreating — Conventions**
```csharp
// LEGACY: EF6 convention removal
protected override void OnModelCreating(DbModelBuilder modelBuilder)
{
    modelBuilder.Conventions.Remove<PluralizingTableNameConvention>();
}

// .NET 10: EF Core explicit table mapping
protected override void OnModelCreating(ModelBuilder modelBuilder)
{
    modelBuilder.Entity<Student>().ToTable("Student");
    modelBuilder.Entity<Course>().ToTable("Course");
    // ... etc.
}
```
*Explanation: EF Core does not have `PluralizingTableNameConvention`. Use explicit `ToTable()` calls to control table names.*

---

**Rule 26: Many-to-Many Relationship**
```csharp
// LEGACY: EF6 fluent API
modelBuilder.Entity<Course>()
    .HasMany(c => c.Instructors).WithMany(i => i.Courses)
    .Map(t => t.MapLeftKey("CourseID").MapRightKey("InstructorID").ToTable("CourseInstructor"));

// .NET 10: EF Core fluent API
modelBuilder.Entity<Course>()
    .HasMany(c => c.Instructors)
    .WithMany(i => i.Courses)
    .UsingEntity(j => j.ToTable("CourseInstructor"));
```
*Explanation: EF Core uses `UsingEntity()` instead of `.Map()` for many-to-many join table configuration.*

---

**Rule 27: DbConfiguration → EnableRetryOnFailure**
```csharp
// LEGACY: EF6 DbConfiguration
public class SchoolConfiguration : DbConfiguration
{
    public SchoolConfiguration()
    {
        SetExecutionStrategy("System.Data.SqlClient", () => new SqlAzureExecutionStrategy());
    }
}

// .NET 10: EF Core options
builder.Services.AddDbContext<SchoolContext>(options =>
    options.UseSqlServer(connectionString, sqlOptions =>
        sqlOptions.EnableRetryOnFailure(
            maxRetryCount: 5,
            maxRetryDelay: TimeSpan.FromSeconds(30),
            errorNumbersToAdd: null)));
```
*Explanation: EF6's `DbConfiguration` class and `SqlAzureExecutionStrategy` are replaced by `EnableRetryOnFailure()` in EF Core's `UseSqlServer()` options.*

---

**Rule 28: EF6 Migrations → EF Core Migrations**
```csharp
// LEGACY: EF6 DbMigrationsConfiguration
internal sealed class Configuration : DbMigrationsConfiguration<SchoolContext>
{
    public Configuration() { AutomaticMigrationsEnabled = false; }
    protected override void Seed(SchoolContext context) { /* ... */ }
}

// .NET 10: EF Core — delete all EF6 migration files, then:
// dotnet ef migrations add InitialCreate
// dotnet ef database update
// Seeding via HasData() in OnModelCreating or IHostedService
```
*Explanation: EF6 migrations are completely incompatible with EF Core. All EF6 migration files must be deleted and new EF Core migrations created.*

---

**Rule 29: Database Initializer → EF Core Seeding**
```csharp
// LEGACY: EF6 DropCreateDatabaseIfModelChanges
public class SchoolInitializer : DropCreateDatabaseIfModelChanges<SchoolContext>
{
    protected override void Seed(SchoolContext context) { /* ... */ }
}

// .NET 10: EF Core HasData seeding
protected override void OnModelCreating(ModelBuilder modelBuilder)
{
    modelBuilder.Entity<Student>().HasData(
        new Student { ID = 1, FirstMidName = "Carson", LastName = "Alexander", EnrollmentDate = new DateTime(2010, 9, 1) }
    );
}
// Or use a hosted service / migration seeder
```
*Explanation: EF6 database initializers do not exist in EF Core. Use `HasData()` in `OnModelCreating` or a startup service for seeding.*

---

**Rule 30: EF6 Interceptor → EF Core Interceptor**
```csharp
// LEGACY: EF6 DbCommandInterceptor
public class SchoolInterceptorLogging : DbCommandInterceptor
{
    public override void ReaderExecuted(DbCommand command, DbCommandInterceptionContext<DbDataReader> interceptionContext)
    { /* ... */ }
}
// Registered in Global.asax: DbInterception.Add(new SchoolInterceptorLogging());

// .NET 10: EF Core IDbCommandInterceptor
public class SchoolCommandInterceptor : DbCommandInterceptor
{
    public override DbDataReader ReaderExecuted(DbCommand command, CommandExecutedEventData eventData, DbDataReader result)
    { /* ... */ return base.ReaderExecuted(command, eventData, result); }
}
// Registered in Program.cs via AddInterceptors()
```
*Explanation: EF Core's interceptor API uses `CommandExecutedEventData` instead of `DbCommandInterceptionContext<T>`. Registration moves to `AddDbContext()` options.*

---

**Rule 31: Explicit Loading**
```csharp
// LEGACY: EF6 explicit loading
db.Entry(selectedCourse).Collection(x => x.Enrollments).Load();
db.Entry(enrollment).Reference(x => x.Student).Load();

// .NET 10: EF Core explicit loading (async)
await _db.Entry(selectedCourse).Collection(x => x.Enrollments).LoadAsync();
await _db.Entry(enrollment).Reference(x => x.Student).LoadAsync();
```
*Explanation: EF Core supports the same explicit loading API but with async variants. Use `LoadAsync()` for non-blocking I/O.*

---

**Rule 32: Entity State Modification**
```csharp
// LEGACY: EF6
db.Entry(course).State = EntityState.Modified;
db.SaveChanges();

// .NET 10: EF Core (same API, but prefer Update())
_db.Update(course);
await _db.SaveChangesAsync();
```
*Explanation: `EntityState.Modified` still works in EF Core, but `_db.Update(entity)` is the idiomatic EF Core approach.*

---

### Category 5: Authentication & Security

**Rule 33: AntiForgery Token**
```cshtml
<!-- LEGACY -->
@Html.AntiForgeryToken()
[ValidateAntiForgeryToken] // on action

<!-- .NET 10 -->
<!-- Form Tag Helper auto-includes anti-forgery token -->
<form asp-action="Create" method="post">
    <!-- token injected automatically -->
</form>
[ValidateAntiForgeryToken] // still supported, same attribute
```
*Explanation: The `<form>` Tag Helper automatically injects the anti-forgery token. The `[ValidateAntiForgeryToken]` attribute is unchanged.*

---

### Category 6: Logging

**Rule 34: Custom Logger → Microsoft.Extensions.Logging**
```csharp
// LEGACY: Custom ILogger interface + Trace-based Logger
public interface ILogger { void Information(string message); /* ... */ }
public class Logger : ILogger
{
    public void Information(string message) { Trace.TraceInformation(message); }
}

// .NET 10: Microsoft.Extensions.Logging
// Inject ILogger<T> via constructor
public class SchoolCommandInterceptor
{
    private readonly ILogger<SchoolCommandInterceptor> _logger;
    public SchoolCommandInterceptor(ILogger<SchoolCommandInterceptor> logger) { _logger = logger; }
    // Use: _logger.LogInformation("...");
}
```
*Explanation: The custom `ILogger` interface conflicts with `Microsoft.Extensions.Logging.ILogger`. Rename the custom interface or replace it entirely with the built-in logging abstractions.*

---

**Rule 35: ViewBag Usage (Preserved)**
```csharp
// LEGACY and .NET 10: ViewBag is still supported
ViewBag.Title = "Students";
ViewBag.NameSortParm = "name_desc";
// No change required — ViewBag works identically in ASP.NET Core MVC
```
*Explanation: `ViewBag` is fully supported in ASP.NET Core MVC. No migration needed, though `ViewData` or strongly-typed ViewModels are preferred.*

---

**Rule 36: SelectList in ViewBag**
```csharp
// LEGACY
ViewBag.DepartmentID = new SelectList(db.Departments, "DepartmentID", "Name");

// .NET 10 (same pattern, async recommended)
ViewBag.DepartmentID = new SelectList(await _db.Departments.ToListAsync(), "DepartmentID", "Name");
```
*Explanation: `SelectList` is available in `Microsoft.AspNetCore.Mvc.Rendering` and works identically. Add `await` for async data loading.*

---

**Rule 37: Bind Attribute**
```csharp
// LEGACY
public ActionResult Create([Bind(Include = "LastName,FirstMidName,EnrollmentDate")] Student student)

// .NET 10 (same syntax supported)
public IActionResult Create([Bind("LastName,FirstMidName,EnrollmentDate")] Student student)
```
*Explanation: The `[Bind]` attribute syntax changes slightly — `Include =` is dropped. The attribute is still supported in ASP.NET Core.*

---

**Rule 38: Include() for Eager Loading**
```csharp
// LEGACY: EF6
var courses = db.Courses.Include(c => c.Department);
var instructors = db.Instructors.Include(i => i.Courses.Select(c => c.Department));

// .NET 10: EF Core (ThenInclude for nested)
var courses = _db.Courses.Include(c => c.Department);
var instructors = _db.Instructors
    .Include(i => i.Courses)
        .ThenInclude(c => c.Department);
```
*Explanation: EF Core does not support `Include(i => i.Courses.Select(c => c.Department))`. Use `ThenInclude()` for nested eager loading.*

---

**Rule 39: Connection String Location**
```xml
<!-- LEGACY: web.config -->
<connectionStrings>
  <add name="SchoolContext" connectionString="Data Source=(LocalDb)\MSSQLLocalDB;Initial Catalog=ContosoUniversity1;Integrated Security=SSPI;"
       providerName="System.Data.SqlClient" />
</connectionStrings>
```
```json
// .NET 10: appsettings.json
{
  "ConnectionStrings": {
    "SchoolContext": "Server=(localdb)\\mssqllocaldb;Database=ContosoUniversity;Trusted_Connection=True;MultipleActiveResultSets=true"
  }
}
```
*Explanation: Connection strings move from `web.config` to `appsettings.json`. Access via `builder.Configuration.GetConnectionString("SchoolContext")`.*

---

**Rule 40: Static Files**
```
// LEGACY: Files in /Content/ and /Scripts/ are served automatically by IIS
Content/bootstrap.css → served as /Content/bootstrap.css
Scripts/jquery-1.10.2.js → served as /Scripts/jquery-1.10.2.js

// .NET 10: Files must be in wwwroot/
wwwroot/css/bootstrap.min.css → served as /css/bootstrap.min.css
wwwroot/js/jquery-3.7.1.min.js → served as /js/jquery-3.7.1.min.js
// Requires: app.UseStaticFiles() in Program.cs
```
*Explanation: ASP.NET Core only serves static files from `wwwroot/` by default. `app.UseStaticFiles()` must be called in `Program.cs`.*

---

## 6. Data Strategy

### 6.1 Recommended Approach: Code-First with EF Core Migrations

Since the application already uses EF6 Code-First with migrations, the recommended approach is to:
1. Delete all EF6 migration files
2. Keep the model classes (they are compatible)
3. Update `SchoolContext` for EF Core
4. Create new EF Core migrations

### 6.2 EF Core Scaffold Commands (Database-First Alternative)

If the existing database schema should be the source of truth:

```bash
# Step 1: Install EF Core tools
dotnet tool install --global dotnet-ef

# Step 2: Add required packages to project
dotnet add package Microsoft.EntityFrameworkCore.SqlServer --version 10.0.0
dotnet add package Microsoft.EntityFrameworkCore.Tools --version 10.0.0
dotnet add package Microsoft.EntityFrameworkCore.Design --version 10.0.0

# Step 3: Scaffold DbContext and models from existing database
dotnet ef dbcontext scaffold \
  "Server=(localdb)\mssqllocaldb;Database=ContosoUniversity;Trusted_Connection=True" \
  Microsoft.EntityFrameworkCore.SqlServer \
  --output-dir Models/Generated \
  --context-dir DAL \
  --context SchoolContext \
  --data-annotations \
  --force \
  --project ContosoUniversity

# Parameters explained:
# "Server=..." — connection string to existing database
# Microsoft.EntityFrameworkCore.SqlServer — EF Core SQL Server provider
# --output-dir Models/Generated — where to place generated entity classes
# --context-dir DAL — where to place the generated DbContext
# --context SchoolContext — name of the generated DbContext class
# --data-annotations — use data annotations instead of fluent API where possible
# --force — overwrite existing files
# --project ContosoUniversity — target project name
```

### 6.3 Code-First Migration Commands

```bash
# Step 1: Create initial migration (after updating SchoolContext for EF Core)
dotnet ef migrations add InitialCreate \
  --project ContosoUniversity \
  --startup-project ContosoUniversity \
  --output-dir Migrations

# Step 2: Apply migration to database
dotnet ef database update \
  --project ContosoUniversity \
  --startup-project ContosoUniversity

# Step 3: Future schema changes
dotnet ef migrations add AddNewColumn \
  --project ContosoUniversity

dotnet ef database update \
  --project ContosoUniversity

# Step 4: Rollback to specific migration
dotnet ef database update PreviousMigrationName \
  --project ContosoUniversity

# Step 5: Remove last migration (if not applied)
dotnet ef migrations remove \
  --project ContosoUniversity

# Step 6: Generate SQL script for production deployment
dotnet ef migrations script \
  --project ContosoUniversity \
  --output migration.sql \
  --idempotent
# --idempotent generates a script safe to run multiple times
```

### 6.4 DbContext Configuration

```csharp
// Program.cs
builder.Services.AddDbContext<SchoolContext>(options =>
{
    options.UseSqlServer(
        builder.Configuration.GetConnectionString("SchoolContext"),
        sqlServerOptions =>
        {
            sqlServerOptions.EnableRetryOnFailure(
                maxRetryCount: 5,
                maxRetryDelay: TimeSpan.FromSeconds(30),
                errorNumbersToAdd: null);
            sqlServerOptions.CommandTimeout(60);
        });

    if (builder.Environment.IsDevelopment())
    {
        options.EnableSensitiveDataLogging();
        options.EnableDetailedErrors();
    }
});
```

### 6.5 Data Seeding Strategy

```csharp
// Option A: HasData in OnModelCreating (recommended for static reference data)
protected override void OnModelCreating(ModelBuilder modelBuilder)
{
    modelBuilder.Entity<Student>().HasData(
        new Student { ID = 1, FirstMidName = "Carson", LastName = "Alexander", EnrollmentDate = new DateTime(2010, 9, 1) },
        new Student { ID = 2, FirstMidName = "Meredith", LastName = "Alonso", EnrollmentDate = new DateTime(2012, 9, 1) }
    );
}

// Option B: Startup seeder service (recommended for complex seeding)
public class DatabaseSeeder
{
    public static async Task SeedAsync(IServiceProvider serviceProvider)
    {
        using var scope = serviceProvider.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<SchoolContext>();
        await context.Database.MigrateAsync();
        if (!await context.Students.AnyAsync())
        {
            context.Students.AddRange(/* seed data */);
            await context.SaveChangesAsync();
        }
    }
}
// In Program.cs:
await DatabaseSeeder.SeedAsync(app.Services);
```

---

## 7. Authentication Migration Guidance

> **Note:** The ContosoUniversity application does not use authentication. The following guidance is provided for completeness and future reference.

### 7.A Forms Authentication → Cookie Authentication

**Legacy web.config:**
```xml
<system.web>
  <authentication mode="Forms">
    <forms loginUrl="~/Account/Login" timeout="2880" />
  </authentication>
</system.web>
```

**Target Program.cs:**
```csharp
builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme)
    .AddCookie(options =>
    {
        options.LoginPath = "/Account/Login";
        options.LogoutPath = "/Account/Logout";
        options.ExpireTimeSpan = TimeSpan.FromMinutes(2880);
        options.SlidingExpiration = true;
    });

// In pipeline:
app.UseAuthentication();
app.UseAuthorization();
```

**Login Action (target):**
```csharp
[HttpPost]
[ValidateAntiForgeryToken]
public async Task<IActionResult> Login(LoginViewModel model)
{
    if (ModelState.IsValid)
    {
        // Validate credentials
        var claims = new List<Claim>
        {
            new Claim(ClaimTypes.Name, model.UserName),
            new Claim(ClaimTypes.Role, "User")
        };
        var identity = new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme);
        var principal = new ClaimsPrincipal(identity);
        await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme, principal);
        return RedirectToAction("Index", "Home");
    }
    return View(model);
}
```

### 7.B ASP.NET Identity 2.x → ASP.NET Core Identity

**Target Program.cs:**
```csharp
builder.Services.AddDbContext<ApplicationDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));

builder.Services.AddIdentity<ApplicationUser, IdentityRole>(options =>
{
    options.Password.RequireDigit = true;
    options.Password.RequiredLength = 8;
    options.Lockout.MaxFailedAccessAttempts = 5;
})
.AddEntityFrameworkStores<ApplicationDbContext>()
.AddDefaultTokenProviders();
```

**Database Schema Compatibility:**
- ASP.NET Core Identity uses the same table structure as ASP.NET Identity 2.x
- Run the following migration to update schema:
  ```bash
  dotnet ef migrations add UpdateIdentitySchema
  dotnet ef database update
  ```
- Key table changes: `AspNetUsers.Id` type may need updating from `nvarchar(128)` to `nvarchar(450)`

---

## 8. Blockers and Mitigations

### Blocker 1: System.Web Namespace — Critical

**Description:** The entire application depends on `System.Web`, which does not exist in .NET 10. This affects all controllers, views, App_Start files, and some ViewModels.

**Impact:** High — Prevents compilation on .NET 10

**Affected Files:**
- `Controllers/StudentsController.cs` (line 7: `using System.Web;`, line 8: `using System.Web.Mvc;`)
- `Controllers/CourseController.cs` (line 7: `using System.Web;`, line 8: `using System.Web.Mvc;`)
- `Controllers/InstructorController.cs` (line 7: `using System.Web;`, line 8: `using System.Web.Mvc;`)
- `Controllers/HomeController.cs` (line 7: `using System.Web;`, line 8: `using System.Web.Mvc;`)
- `App_Start/RouteConfig.cs` (lines 4–6)
- `App_Start/FilterConfig.cs` (lines 1–2)
- `App_Start/BundleConfig.cs` (lines 1–2)
- `Global.asax.cs` (lines 2–5)
- `ViewModels/InstructorIndexData.cs` (line 4)
- `DAL/SchoolInitializer.cs` (line 4)

**Mitigation:**
1. Replace `using System.Web.Mvc;` with `using Microsoft.AspNetCore.Mvc;`
2. Replace `using System.Web;` with appropriate ASP.NET Core namespaces
3. Replace `using System.Web.Optimization;` with `using WebOptimizer;`
4. Replace `using System.Web.Routing;` — routing is built into ASP.NET Core
5. Remove `using System.Web;` from ViewModels (not needed)

---

### Blocker 2: Entity Framework 6 — Critical

**Description:** The application uses EF6 (`EntityFramework 6.1.3`), which is incompatible with .NET 10. EF6 requires the full .NET Framework.

**Impact:** High — Complete data layer rewrite required

**Affected Files:**
- `DAL/SchoolContext.cs` — EF6 `DbContext`, `DbModelBuilder`
- `DAL/SchoolConfiguration.cs` — EF6 `DbConfiguration`, `SqlAzureExecutionStrategy`
- `DAL/SchoolInitializer.cs` — EF6 `DropCreateDatabaseIfModelChanges<T>`
- `DAL/SchoolInterceptorLogging.cs` — EF6 `DbCommandInterceptor`, `DbCommandInterceptionContext<T>`
- `DAL/SchoolInterceptorTransientErrors.cs` — EF6 `DbCommandInterceptor`
- `Migrations/Configuration.cs` — EF6 `DbMigrationsConfiguration<T>`
- All 6 migration files — EF6 `DbMigration` base class
- All controllers — `db.Students.Find()`, `db.SaveChanges()`, `RetryLimitExceededException`

**Mitigation:**
1. Replace `EntityFramework 6.1.3` with `Microsoft.EntityFrameworkCore.SqlServer 10.0.0`
2. Update `SchoolContext` constructor to accept `DbContextOptions<SchoolContext>`
3. Replace `DbModelBuilder` with `ModelBuilder` in `OnModelCreating`
4. Delete all EF6 migration files and regenerate with `dotnet ef migrations add`
5. Replace `DbConfiguration` with `EnableRetryOnFailure()` in `Program.cs`
6. Replace EF6 interceptors with EF Core `IDbCommandInterceptor`
7. Replace `RetryLimitExceededException` with `DbUpdateException`

---

### Blocker 3: Legacy .csproj Format — Critical

**Description:** The project uses the old MSBuild-style `.csproj` format with explicit file includes, `packages.config`, and `HintPath` references. This format is incompatible with the .NET 10 SDK.

**Impact:** High — Project cannot be loaded or built with .NET 10 SDK

**Affected File:** `ContosoUniversity.csproj`

**Mitigation:**
Replace the entire `.csproj` with SDK-style format:
```xml
<Project Sdk="Microsoft.NET.Sdk.Web">
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="Microsoft.EntityFrameworkCore.SqlServer" Version="10.0.0" />
    <PackageReference Include="Microsoft.EntityFrameworkCore.Tools" Version="10.0.0" />
    <PackageReference Include="X.PagedList.Mvc.Core" Version="9.1.2" />
    <PackageReference Include="LigerShark.WebOptimizer.Core" Version="3.0.457" />
    <PackageReference Include="Microsoft.ApplicationInsights.AspNetCore" Version="2.22.0" />
    <PackageReference Include="Newtonsoft.Json" Version="13.0.3" />
  </ItemGroup>
</Project>
```

---

### Blocker 4: Global.asax Application Lifecycle — Critical

**Description:** `Global.asax` and `Global.asax.cs` use `System.Web.HttpApplication` which does not exist in .NET 10. The `Application_Start()` event has no direct equivalent.

**Impact:** High — Application startup logic will not execute

**Affected File:** `Global.asax.cs` (all lines)

**Mitigation:**
Map each `Application_Start()` call to `Program.cs`:
```csharp
// Global.asax: AreaRegistration.RegisterAllAreas()
// → Not needed unless using Areas; if Areas exist, they auto-register in ASP.NET Core

// Global.asax: FilterConfig.RegisterGlobalFilters(GlobalFilters.Filters)
// → builder.Services.AddControllersWithViews(o => o.Filters.Add<HandleErrorAttribute>())

// Global.asax: RouteConfig.RegisterRoutes(RouteTable.Routes)
// → app.MapControllerRoute("default", "{controller=Home}/{action=Index}/{id?}")

// Global.asax: BundleConfig.RegisterBundles(BundleTable.Bundles)
// → builder.Services.AddWebOptimizer(pipeline => { ... })

// Global.asax: DbInterception.Add(new SchoolInterceptorTransientErrors())
// → options.EnableRetryOnFailure() + options.AddInterceptors()
```

---

### Blocker 5: PagedList.Mvc System.Web Dependency — Critical

**Description:** `PagedList.Mvc 4.5.0.0` depends on `System.Web.Mvc` and is incompatible with .NET 10.

**Impact:** High — Students Index view will not compile

**Affected Files:**
- `Views/Students/Index.cshtml` (lines 1–2: `@model PagedList.IPagedList<...>`, `@using PagedList.Mvc;`)
- `Controllers/StudentsController.cs` (line 14: `using PagedList;`, return type `students.ToPagedList(...)`)

**Mitigation:**
1. Replace `PagedList` and `PagedList.Mvc` with `X.PagedList` and `X.PagedList.Mvc.Core`
2. Update `@model` directive: `@model X.PagedList.IPagedList<ContosoUniversity.Models.Student>`
3. Update `@using` directive: `@using X.PagedList.Mvc.Core;`
4. Update controller: `return View(await students.ToPagedListAsync(pageNumber, pageSize));`
5. Update pager helper: use `X.PagedList` Tag Helper or HTML helper

---

### Blocker 6: System.Web.Optimization Bundling — High

**Description:** `BundleConfig.cs` uses `System.Web.Optimization` (`Microsoft.AspNet.Web.Optimization 1.1.3`) which is incompatible with .NET 10.

**Impact:** High — CSS and JavaScript will not be bundled/minified; `@Styles.Render()` and `@Scripts.Render()` in `_Layout.cshtml` will throw exceptions

**Affected Files:**
- `App_Start/BundleConfig.cs` (entire file)
- `Views/Shared/_Layout.cshtml` (lines 7, 8, 28, 29, 30)

**Mitigation:**
1. Remove `BundleConfig.cs`
2. Replace `@Styles.Render(...)` and `@Scripts.Render(...)` in `_Layout.cshtml` with direct `<link>` and `<script>` tags
3. Move CSS to `wwwroot/css/`, JS to `wwwroot/js/`
4. Optionally add `LigerShark.WebOptimizer.Core` for bundling/minification

---

### Blocker 7: EF6 Include with Select (Nested Eager Loading) — High

**Description:** `InstructorController.cs` uses EF6-specific nested `Include()` syntax: `.Include(i => i.Courses.Select(c => c.Department))`. This syntax is not supported in EF Core.

**Impact:** High — `InstructorController.Index()` will throw a runtime exception

**Affected File:** `Controllers/InstructorController.cs` (line 22)

**Code Snippet:**
```csharp
.Include(i => i.Courses.Select(c => c.Department))
```

**Mitigation:**
Replace with EF Core `ThenInclude()`:
```csharp
.Include(i => i.Courses)
    .ThenInclude(c => c.Department)
```

---

### Blocker 8: EF6 DbConfiguration Class — High

**Description:** `SchoolConfiguration.cs` inherits from `System.Data.Entity.DbConfiguration` and uses `SqlAzureExecutionStrategy`. Both are EF6-only and do not exist in EF Core.

**Impact:** High — Retry logic will not function; class will not compile

**Affected File:** `DAL/SchoolConfiguration.cs` (entire file)

**Mitigation:**
Delete `SchoolConfiguration.cs` and configure retry in `Program.cs`:
```csharp
options.UseSqlServer(connectionString, o => o.EnableRetryOnFailure(5, TimeSpan.FromSeconds(30), null));
```

---

### Blocker 9: EF6 Database Initializer — High

**Description:** `SchoolInitializer.cs` inherits from `System.Data.Entity.DropCreateDatabaseIfModelChanges<SchoolContext>`. This class does not exist in EF Core.

**Impact:** High — Database initialization/seeding will not work

**Affected File:** `DAL/SchoolInitializer.cs` (entire file)

**Mitigation:**
1. Delete `SchoolInitializer.cs`
2. Implement seeding using EF Core `HasData()` in `OnModelCreating` or a startup seeder service
3. Use `dotnet ef database update` to apply migrations

---

### Blocker 10: EF6 Interceptor API — High

**Description:** `SchoolInterceptorLogging.cs` and `SchoolInterceptorTransientErrors.cs` use EF6's `DbCommandInterceptor` with `DbCommandInterceptionContext<T>` generic parameter. EF Core's interceptor API is different.

**Impact:** High — Logging and transient error simulation will not compile

**Affected Files:**
- `DAL/SchoolInterceptorLogging.cs` (entire file)
- `DAL/SchoolInterceptorTransientErrors.cs` (entire file)

**Mitigation:**
Rewrite using EF Core's `DbCommandInterceptor`:
```csharp
public class SchoolCommandInterceptor : DbCommandInterceptor
{
    public override DbDataReader ReaderExecuted(DbCommand command, CommandExecutedEventData eventData, DbDataReader result)
    {
        // logging logic
        return base.ReaderExecuted(command, eventData, result);
    }
}
```

---

### Blocker 11: EF6 Migrations — High

**Description:** All 6 migration files under `Migrations/` use EF6's `DbMigration` base class and `DbMigrationsConfiguration<T>`. These are completely incompatible with EF Core.

**Impact:** High — Migrations will not compile or run

**Affected Files:** All files in `Migrations/` folder (12 files including `.Designer.cs` and `.resx`)

**Mitigation:**
1. Delete all files in `Migrations/` folder
2. Create new EF Core migrations:
   ```bash
   dotnet ef migrations add InitialCreate
   dotnet ef database update
   ```

---

### Blocker 12: Custom ILogger Interface Naming Conflict — Medium

**Description:** `Logging/ILogger.cs` defines a custom `ILogger` interface in the `ContosoUniversity.Logging` namespace. This conflicts with `Microsoft.Extensions.Logging.ILogger` which is the standard logging abstraction in .NET 10.

**Impact:** Medium — Naming conflict causes ambiguity; `using` statements in files that reference both will fail

**Affected Files:**
- `Logging/ILogger.cs`
- `Logging/Logger.cs`
- `DAL/SchoolInterceptorLogging.cs` (line 10: `using ContosoUniversity.Logging;`)
- `DAL/SchoolInterceptorTransientErrors.cs` (line 10: `using ContosoUniversity.Logging;`)

**Mitigation:**
Option A: Rename custom interface to `ISchoolLogger` and update all references.
Option B: Replace entirely with `Microsoft.Extensions.Logging.ILogger<T>` injected via DI.
Option B is recommended:
```csharp
// Inject in constructor
private readonly ILogger<SchoolCommandInterceptor> _logger;
// Use: _logger.LogInformation("...");
```

---

### Blocker 13: Synchronous Database Operations — Medium

**Description:** All controller actions use synchronous EF6 methods (`db.Students.Find()`, `db.SaveChanges()`, `db.Students.ToList()`). ASP.NET Core strongly discourages synchronous I/O on request threads.

**Impact:** Medium — Thread pool starvation under load; ASP.NET Core may throw `InvalidOperationException` if synchronous I/O is disabled

**Affected Files:** All 4 controllers (multiple lines each)

**Mitigation:**
Convert all database calls to async:
```csharp
// Before
var student = db.Students.Find(id);
db.SaveChanges();
var list = db.Students.ToList();

// After
var student = await _db.Students.FindAsync(id);
await _db.SaveChangesAsync();
var list = await _db.Students.ToListAsync();
```

---

### Blocker 14: Views/Web.config — Medium

**Description:** `Views/Web.config` configures the Razor view engine with `System.Web.Mvc` namespaces and `MvcWebRazorHostFactory`. This file is not used in ASP.NET Core.

**Impact:** Medium — Namespace imports and view configuration will not apply

**Affected File:** `Views/Web.config` (entire file)

**Mitigation:**
1. Delete `Views/Web.config`
2. Create `Views/_ViewImports.cshtml`:
   ```cshtml
   @using ContosoUniversity
   @using ContosoUniversity.Models
   @using ContosoUniversity.ViewModels
   @addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers
   ```

---

### Blocker 15: Static Files Location — Medium

**Description:** CSS files are in `Content/` and JavaScript files are in `Scripts/`. ASP.NET Core only serves static files from `wwwroot/` by default.

**Impact:** Medium — All CSS and JavaScript will return 404 errors

**Affected Folders:** `Content/`, `Scripts/`, `fonts/`

**Mitigation:**
1. Create `wwwroot/css/`, `wwwroot/js/`, `wwwroot/fonts/` directories
2. Move all CSS files from `Content/` to `wwwroot/css/`
3. Move all JS files from `Scripts/` to `wwwroot/js/`
4. Move font files from `fonts/` to `wwwroot/fonts/`
5. Update all `<link>` and `<script>` references in views
6. Upgrade jQuery from 1.10.2 to 3.7.x and Bootstrap from 3.0.0 to 5.x

---

### Blocker 16: ApplicationInsights.config — Low

**Description:** `ApplicationInsights.config` is the legacy XML-based configuration for Application Insights. This is not used in ASP.NET Core.

**Impact:** Low — Application Insights telemetry will not be configured

**Affected File:** `ApplicationInsights.config`

**Mitigation:**
1. Delete `ApplicationInsights.config`
2. Add `Microsoft.ApplicationInsights.AspNetCore` NuGet package
3. Configure in `Program.cs`:
   ```csharp
   builder.Services.AddApplicationInsightsTelemetry();
   ```
4. Add instrumentation key to `appsettings.json`:
   ```json
   { "ApplicationInsights": { "InstrumentationKey": "your-key-here" } }
   ```

---

### Blocker 17: HttpModule for Application Insights — Low

**Description:** `web.config` registers `ApplicationInsightsHttpModule` as an HTTP module. HTTP modules do not exist in ASP.NET Core.

**Impact:** Low — Application Insights request tracking will not work until migrated

**Affected File:** `Web.config` (lines 14–16, 28–31)

**Mitigation:**
Remove the `<httpModules>` and `<modules>` entries from `web.config`. The `Microsoft.ApplicationInsights.AspNetCore` package automatically registers the necessary middleware.

---

### Blocker 18: Properties/AssemblyInfo.cs — Low

**Description:** `Properties/AssemblyInfo.cs` contains assembly metadata attributes. In SDK-style projects, these are auto-generated and the file causes duplicate attribute errors.

**Impact:** Low — Build error due to duplicate assembly attributes

**Affected File:** `Properties/AssemblyInfo.cs`

**Mitigation:**
Delete `Properties/AssemblyInfo.cs`. SDK-style projects auto-generate assembly info from `.csproj` properties. If custom attributes are needed, add them to the `.csproj`:
```xml
<PropertyGroup>
  <AssemblyTitle>ContosoUniversity</AssemblyTitle>
  <Company>Contoso</Company>
  <Copyright>Copyright © 2025</Copyright>
</PropertyGroup>
```

---

### Blocker 19: Reflection-Based SqlException Creation — Low

**Description:** `SchoolInterceptorTransientErrors.cs` uses reflection to create `SqlException` instances for testing purposes. The internal constructor signatures of `SqlException` may differ in .NET 10.

**Impact:** Low — Test error simulation may fail at runtime

**Affected File:** `DAL/SchoolInterceptorTransientErrors.cs` (lines 30–45)

**Mitigation:**
Replace reflection-based `SqlException` creation with a proper test double or use `SqlException.CreateException()` if available, or wrap in a custom exception class for testing purposes. In production code, remove this class entirely and rely on EF Core's `EnableRetryOnFailure()`.

---

## 9. Unit Testing Framework

### 9.1 Test Project Setup

```bash
# Create test project
dotnet new xunit -n ContosoUniversity.Tests -f net10.0
dotnet sln ContosoUniversity.sln add ContosoUniversity.Tests/ContosoUniversity.Tests.csproj
dotnet add ContosoUniversity.Tests reference ContosoUniversity
```

**ContosoUniversity.Tests.csproj:**
```xml
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
    <IsPackable>false</IsPackable>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="Microsoft.NET.Test.Sdk" Version="17.11.1" />
    <PackageReference Include="xunit" Version="2.9.2" />
    <PackageReference Include="xunit.runner.visualstudio" Version="2.8.2" />
    <PackageReference Include="Moq" Version="4.20.72" />
    <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="10.0.0" />
    <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.0" />
    <PackageReference Include="FluentAssertions" Version="6.12.1" />
  </ItemGroup>
  <ItemGroup>
    <ProjectReference Include="..\ContosoUniversity\ContosoUniversity.csproj" />
  </ItemGroup>
</Project>
```

### 9.2 DbContext Test Helper

```csharp
// Tests/Helpers/TestDbContextFactory.cs
using ContosoUniversity.DAL;
using Microsoft.EntityFrameworkCore;

namespace ContosoUniversity.Tests.Helpers
{
    public static class TestDbContextFactory
    {
        public static SchoolContext CreateInMemoryContext(string dbName = "TestDb")
        {
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: dbName + Guid.NewGuid().ToString())
                .Options;
            var context = new SchoolContext(options);
            context.Database.EnsureCreated();
            return context;
        }

        public static SchoolContext CreateSeededContext()
        {
            var context = CreateInMemoryContext();
            context.Students.AddRange(
                new Models.Student { ID = 1, FirstMidName = "Carson", LastName = "Alexander", EnrollmentDate = new DateTime(2010, 9, 1) },
                new Models.Student { ID = 2, FirstMidName = "Meredith", LastName = "Alonso", EnrollmentDate = new DateTime(2012, 9, 1) }
            );
            context.SaveChanges();
            return context;
        }
    }
}
```

### 9.3 Controller Unit Tests

```csharp
// Tests/Controllers/StudentsControllerTests.cs
using ContosoUniversity.Controllers;
using ContosoUniversity.Tests.Helpers;
using Microsoft.AspNetCore.Mvc;
using Xunit;
using FluentAssertions;

namespace ContosoUniversity.Tests.Controllers
{
    public class StudentsControllerTests : IDisposable
    {
        private readonly SchoolContext _context;
        private readonly StudentsController _controller;

        public StudentsControllerTests()
        {
            _context = TestDbContextFactory.CreateSeededContext();
            _controller = new StudentsController(_context);
        }

        [Fact]
        public async Task Index_ReturnsViewResult_WithPagedStudents()
        {
            // Act
            var result = await _controller.Index(null, null, null, null);

            // Assert
            result.Should().BeOfType<ViewResult>();
            var viewResult = (ViewResult)result;
            viewResult.Model.Should().NotBeNull();
        }

        [Fact]
        public async Task Details_ReturnsNotFound_WhenIdIsNull()
        {
            // Act
            var result = await _controller.Details(null);

            // Assert
            result.Should().BeOfType<BadRequestResult>();
        }

        [Fact]
        public async Task Details_ReturnsNotFound_WhenStudentDoesNotExist()
        {
            // Act
            var result = await _controller.Details(999);

            // Assert
            result.Should().BeOfType<NotFoundResult>();
        }

        [Fact]
        public async Task Details_ReturnsViewResult_WhenStudentExists()
        {
            // Act
            var result = await _controller.Details(1);

            // Assert
            result.Should().BeOfType<ViewResult>();
            var viewResult = (ViewResult)result;
            viewResult.Model.Should().BeOfType<Models.Student>();
        }

        [Fact]
        public async Task Create_Post_RedirectsToIndex_WhenModelIsValid()
        {
            // Arrange
            var student = new Models.Student
            {
                FirstMidName = "Test",
                LastName = "Student",
                EnrollmentDate = DateTime.Now
            };

            // Act
            var result = await _controller.Create(student);

            // Assert
            result.Should().BeOfType<RedirectToActionResult>();
            ((RedirectToActionResult)result).ActionName.Should().Be("Index");
        }

        [Fact]
        public async Task Delete_Post_RedirectsToIndex_WhenSuccessful()
        {
            // Act
            var result = await _controller.Delete(1);

            // Assert
            result.Should().BeOfType<RedirectToActionResult>();
            ((RedirectToActionResult)result).ActionName.Should().Be("Index");
        }

        [Fact]
        public async Task Index_FiltersStudents_BySearchString()
        {
            // Act
            var result = await _controller.Index(null, null, "Alexander", null);

            // Assert
            var viewResult = result.Should().BeOfType<ViewResult>().Subject;
            var model = viewResult.Model as X.PagedList.IPagedList<Models.Student>;
            model.Should().NotBeNull();
            model!.Count.Should().Be(1);
        }

        public void Dispose()
        {
            _context.Dispose();
            _controller.Dispose();
        }
    }
}
```

### 9.4 Integration Tests

```csharp
// Tests/Integration/StudentsIntegrationTests.cs
using Microsoft.AspNetCore.Mvc.Testing;
using Xunit;
using FluentAssertions;

namespace ContosoUniversity.Tests.Integration
{
    public class StudentsIntegrationTests : IClassFixture<WebApplicationFactory<Program>>
    {
        private readonly HttpClient _client;

        public StudentsIntegrationTests(WebApplicationFactory<Program> factory)
        {
            _client = factory.WithWebHostBuilder(builder =>
            {
                builder.ConfigureServices(services =>
                {
                    // Replace real DbContext with in-memory for tests
                    var descriptor = services.SingleOrDefault(d => d.ServiceType == typeof(DbContextOptions<SchoolContext>));
                    if (descriptor != null) services.Remove(descriptor);
                    services.AddDbContext<SchoolContext>(options =>
                        options.UseInMemoryDatabase("IntegrationTestDb"));
                });
            }).CreateClient();
        }

        [Fact]
        public async Task Get_StudentsIndex_ReturnsSuccessStatusCode()
        {
            var response = await _client.GetAsync("/Students");
            response.StatusCode.Should().Be(System.Net.HttpStatusCode.OK);
        }

        [Fact]
        public async Task Get_StudentsCreate_ReturnsSuccessStatusCode()
        {
            var response = await _client.GetAsync("/Students/Create");
            response.StatusCode.Should().Be(System.Net.HttpStatusCode.OK);
        }
    }
}
```

### 9.5 Test Coverage Recommendations

| Component | Test Type | Priority | Coverage Target |
|---|---|---|---|
| `StudentsController` | Unit | High | 90% |
| `CourseController` | Unit | High | 90% |
| `InstructorController` | Unit | High | 85% |
| `HomeController` | Unit | Medium | 80% |
| `SchoolContext` | Integration | High | 85% |
| `SchoolCommandInterceptor` | Unit | Medium | 75% |
| Views (routing) | Integration | Medium | Key routes |
| Data seeding | Integration | Low | Smoke test |

---

## 10. Build Verification and Solution File Guidance

> **IMPORTANT:** This section describes steps the team must perform **after** completing the migration. Do NOT run these commands during the analysis phase.

### 10.1 Solution File Creation

After creating the migrated project, the team must create a solution file:

```bash
# Navigate to the workspace root
cd "/modernize-data/studio-data/TNT1001/APP558985/transformed-code/125/studio-workspace/comp net10"

# Create solution file
dotnet new sln -n ContosoUniversity

# Add main project to solution
dotnet sln ContosoUniversity.sln add ContosoUniversity/ContosoUniversity.csproj

# Add test project to solution (after creating it)
dotnet sln ContosoUniversity.sln add ContosoUniversity.Tests/ContosoUniversity.Tests.csproj

# Verify solution contents
dotnet sln ContosoUniversity.sln list
```

### 10.2 Build Verification Steps

After completing all migration steps, the team must verify a successful build:

```bash
# Step 1: Restore NuGet packages
dotnet restore ContosoUniversity.sln

# Step 2: Build the solution (expected: Build succeeded, 0 Error(s))
dotnet build ContosoUniversity.sln --configuration Release

# Step 3: Run unit tests
dotnet test ContosoUniversity.sln --configuration Release --logger "console;verbosity=detailed"

# Step 4: Verify EF Core migrations
dotnet ef migrations list --project ContosoUniversity

# Step 5: Apply migrations to development database
dotnet ef database update --project ContosoUniversity

# Step 6: Run the application locally
dotnet run --project ContosoUniversity
```

### 10.3 Build Success Criteria

The build is considered successful when:
- [ ] `dotnet restore` completes with 0 errors
- [ ] `dotnet build` reports `Build succeeded` with 0 errors and 0 warnings (or only acceptable warnings)
- [ ] `dotnet test` reports all tests passing
- [ ] Application starts and responds to `http://localhost:5000/`
- [ ] All routes return HTTP 200: `/`, `/Students`, `/Course`, `/Instructor`, `/Home/About`
- [ ] Database migrations apply successfully
- [ ] No `System.Web` references remain in the compiled output

---

## 11. Final EXECUTION_PLAN_JSON Summary

```json
{
  "executionPlan": {
    "projectMetadata": {
      "projectName": "ContosoUniversity",
      "sourceFramework": "ASP.NET MVC 5.2.3 on .NET Framework 4.7",
      "targetFramework": "ASP.NET Core MVC on .NET 10",
      "architecture": "MVC-Only (Single Project)",
      "analysisDate": "2025-07-14",
      "estimatedDuration": "7-8 weeks",
      "teamSize": "2-3 developers",
      "totalIssues": 47,
      "criticalIssues": 8,
      "highIssues": 14,
      "mediumIssues": 16,
      "lowIssues": 9,
      "compatibilityScore": 38
    },
    "phases": [
      {
        "phase": 1,
        "name": "Pre-Migration Assessment",
        "duration": "Week 1",
        "tasks": [
          "Complete codebase inventory",
          "Document all routes",
          "Identify all System.Web dependencies",
          "Identify all EF6-specific APIs",
          "Create Git migration branch"
        ],
        "deliverables": ["Migration analysis report", "Git branch"],
        "validationCheckpoint": "All routes documented, all blockers identified"
      },
      {
        "phase": 2,
        "name": "Environment Setup",
        "duration": "Week 1-2",
        "tasks": [
          "Install .NET 10 SDK",
          "Create new SDK-style project",
          "Create solution file",
          "Add NuGet packages",
          "Verify dotnet restore"
        ],
        "deliverables": ["New .csproj", "Solution .sln file", "Restored packages"],
        "validationCheckpoint": "dotnet restore succeeds"
      },
      {
        "phase": 3,
        "name": "Core Infrastructure Migration",
        "duration": "Week 2",
        "tasks": [
          "Create Program.cs",
          "Create appsettings.json",
          "Create Views/_ViewImports.cshtml",
          "Move static files to wwwroot/",
          "Configure routing",
          "Configure bundling"
        ],
        "deliverables": ["Program.cs", "appsettings.json", "_ViewImports.cshtml", "wwwroot/ structure"],
        "validationCheckpoint": "Application starts without errors"
      },
      {
        "phase": 4,
        "name": "Data Layer Migration",
        "duration": "Week 3",
        "tasks": [
          "Update SchoolContext for EF Core",
          "Delete EF6 migration files",
          "Create EF Core migrations",
          "Implement data seeding",
          "Migrate interceptors",
          "Remove SchoolConfiguration and SchoolInitializer"
        ],
        "deliverables": ["Updated SchoolContext", "EF Core migrations", "Seeder"],
        "validationCheckpoint": "dotnet ef database update succeeds"
      },
      {
        "phase": 5,
        "name": "Controllers Migration",
        "duration": "Week 3-4",
        "tasks": [
          "Update all using statements",
          "Add constructor injection",
          "Convert to async/await",
          "Replace HttpStatusCodeResult/HttpNotFound",
          "Replace RetryLimitExceededException",
          "Remove Dispose() overrides",
          "Fix ThenInclude() for nested eager loading"
        ],
        "deliverables": ["4 updated controllers"],
        "validationCheckpoint": "All controllers compile without errors"
      },
      {
        "phase": 6,
        "name": "Views Migration",
        "duration": "Week 4-5",
        "tasks": [
          "Replace Html.ActionLink with Tag Helpers",
          "Replace Html.BeginForm with Tag Helpers",
          "Replace Html.DropDownList with Tag Helpers",
          "Replace Styles.Render/Scripts.Render",
          "Replace PagedList.Mvc with X.PagedList.Mvc.Core",
          "Update _Layout.cshtml",
          "Update all 21 view files"
        ],
        "deliverables": ["21 updated view files", "Updated _Layout.cshtml"],
        "validationCheckpoint": "All views render without errors"
      },
      {
        "phase": 7,
        "name": "Authentication Migration",
        "duration": "Week 5",
        "tasks": [
          "Verify no auth layer exists (confirmed)",
          "Add placeholder auth infrastructure if needed"
        ],
        "deliverables": ["Auth configuration (if needed)"],
        "validationCheckpoint": "No auth-related errors"
      },
      {
        "phase": 8,
        "name": "Advanced Features Migration",
        "duration": "Week 5-6",
        "tasks": [
          "Migrate EF Core interceptors",
          "Update logging to Microsoft.Extensions.Logging",
          "Configure Application Insights",
          "Rename custom ILogger to avoid conflicts"
        ],
        "deliverables": ["Updated interceptors", "Updated logging"],
        "validationCheckpoint": "Logging and telemetry functional"
      },
      {
        "phase": 9,
        "name": "Testing and Validation",
        "duration": "Week 6-7",
        "tasks": [
          "Create test project",
          "Write unit tests for all controllers",
          "Write integration tests",
          "Achieve 85%+ code coverage",
          "Run all tests"
        ],
        "deliverables": ["Test project", "Unit tests", "Integration tests", "Coverage report"],
        "validationCheckpoint": "All tests pass, 85%+ coverage"
      },
      {
        "phase": 10,
        "name": "Deployment and Cutover",
        "duration": "Week 7-8",
        "tasks": [
          "Configure CI/CD for .NET 10",
          "Set up production appsettings",
          "Run production migrations",
          "Deploy to staging",
          "UAT testing",
          "Production cutover"
        ],
        "deliverables": ["Deployed application", "Production database migrated"],
        "validationCheckpoint": "All routes return 200, error rate < 0.1%"
      }
    ],
    "folderMapping": {
      "App_Start/RouteConfig.cs": "Program.cs (app.MapControllerRoute)",
      "App_Start/FilterConfig.cs": "Program.cs (builder.Services.AddControllersWithViews)",
      "App_Start/BundleConfig.cs": "Program.cs (WebOptimizer) + wwwroot/",
      "Global.asax": "DELETED",
      "Global.asax.cs": "Program.cs",
      "Web.config": "appsettings.json",
      "Web.Debug.config": "appsettings.Development.json",
      "Web.Release.config": "appsettings.Production.json",
      "Views/Web.config": "Views/_ViewImports.cshtml",
      "Content/": "wwwroot/css/",
      "Scripts/": "wwwroot/js/",
      "fonts/": "wwwroot/fonts/",
      "favicon.ico": "wwwroot/favicon.ico",
      "Controllers/": "Controllers/ (updated)",
      "Views/": "Views/ (updated)",
      "Models/": "Models/ (minimal changes)",
      "ViewModels/": "ViewModels/ (remove System.Web)",
      "DAL/": "DAL/ (EF Core rewrite)",
      "Migrations/": "Migrations/ (delete EF6, regenerate EF Core)",
      "Logging/": "Logging/ (update to MEL)",
      "packages.config": "DELETED (use PackageReference in .csproj)",
      "Properties/AssemblyInfo.cs": "DELETED (SDK auto-generates)"
    },
    "transformationRulesSummary": {
      "totalRules": 40,
      "categories": {
        "coreFrameworkStartup": 6,
        "controllersActions": 8,
        "viewsRazor": 9,
        "dataAccess": 9,
        "authenticationSecurity": 1,
        "logging": 1,
        "viewBagSelectList": 2,
        "staticFiles": 1,
        "bindAttribute": 1,
        "antiForgery": 1,
        "renderSection": 1
      }
    },
    "blockers": [
      { "id": 1, "title": "System.Web Namespace", "severity": "Critical", "effort": "High" },
      { "id": 2, "title": "Entity Framework 6", "severity": "Critical", "effort": "High" },
      { "id": 3, "title": "Legacy .csproj Format", "severity": "Critical", "effort": "Medium" },
      { "id": 4, "title": "Global.asax Application Lifecycle", "severity": "Critical", "effort": "Medium" },
      { "id": 5, "title": "PagedList.Mvc System.Web Dependency", "severity": "Critical", "effort": "Low" },
      { "id": 6, "title": "System.Web.Optimization Bundling", "severity": "High", "effort": "Medium" },
      { "id": 7, "title": "EF6 Include with Select (Nested)", "severity": "High", "effort": "Low" },
      { "id": 8, "title": "EF6 DbConfiguration Class", "severity": "High", "effort": "Low" },
      { "id": 9, "title": "EF6 Database Initializer", "severity": "High", "effort": "Low" },
      { "id": 10, "title": "EF6 Interceptor API", "severity": "High", "effort": "Medium" },
      { "id": 11, "title": "EF6 Migrations", "severity": "High", "effort": "Medium" },
      { "id": 12, "title": "Custom ILogger Naming Conflict", "severity": "Medium", "effort": "Low" },
      { "id": 13, "title": "Synchronous Database Operations", "severity": "Medium", "effort": "Medium" },
      { "id": 14, "title": "Views/Web.config", "severity": "Medium", "effort": "Low" },
      { "id": 15, "title": "Static Files Location", "severity": "Medium", "effort": "Low" },
      { "id": 16, "title": "ApplicationInsights.config", "severity": "Low", "effort": "Low" },
      { "id": 17, "title": "HttpModule for Application Insights", "severity": "Low", "effort": "Low" },
      { "id": 18, "title": "Properties/AssemblyInfo.cs", "severity": "Low", "effort": "Low" },
      { "id": 19, "title": "Reflection-Based SqlException Creation", "severity": "Low", "effort": "Low" }
    ],
    "dataStrategy": {
      "recommendedApproach": "Code-First with EF Core Migrations",
      "alternativeApproach": "Database-First Scaffold",
      "keyCommands": [
        "dotnet ef migrations add InitialCreate",
        "dotnet ef database update",
        "dotnet ef dbcontext scaffold <connectionString> Microsoft.EntityFrameworkCore.SqlServer",
        "dotnet ef migrations script --idempotent --output migration.sql"
      ],
      "retryStrategy": "EnableRetryOnFailure(5, TimeSpan.FromSeconds(30), null)"
    },
    "authenticationStrategy": {
      "currentAuth": "None",
      "migrationRequired": false,
      "futureRecommendation": "Cookie Authentication or ASP.NET Core Identity if auth is added"
    },
    "unitTestingApproach": {
      "framework": "xUnit",
      "mockFramework": "Moq",
      "dbStrategy": "EF Core InMemory Provider",
      "integrationTesting": "Microsoft.AspNetCore.Mvc.Testing (WebApplicationFactory)",
      "coverageTarget": "85%",
      "assertionLibrary": "FluentAssertions"
    },
    "requiredPackages": {
      "production": [
        "Microsoft.EntityFrameworkCore.SqlServer@10.0.0",
        "Microsoft.EntityFrameworkCore.Tools@10.0.0",
        "X.PagedList.Mvc.Core@9.1.2",
        "LigerShark.WebOptimizer.Core@3.0.457",
        "Microsoft.ApplicationInsights.AspNetCore@2.22.0",
        "Newtonsoft.Json@13.0.3"
      ],
      "testing": [
        "xunit@2.9.2",
        "Moq@4.20.72",
        "Microsoft.EntityFrameworkCore.InMemory@10.0.0",
        "Microsoft.AspNetCore.Mvc.Testing@10.0.0",
        "FluentAssertions@6.12.1"
      ],
      "toRemove": [
        "EntityFramework@6.1.3",
        "Microsoft.AspNet.Mvc@5.2.3",
        "Microsoft.AspNet.Web.Optimization@1.1.3",
        "PagedList@1.17.0.0",
        "PagedList.Mvc@4.5.0.0",
        "Microsoft.AspNet.Razor@3.2.3",
        "Microsoft.AspNet.WebPages@3.2.3",
        "Microsoft.Web.Infrastructure@1.0.0.0",
        "WebGrease@1.5.2",
        "Antlr@3.4.1.9004",
        "Microsoft.CodeDom.Providers.DotNetCompilerPlatform@1.0.3",
        "Microsoft.Net.Compilers@1.3.2"
      ]
    },
    "rollbackPlan": {
      "strategy": "Blue-Green Deployment",
      "steps": [
        "Keep legacy application running on original IIS site",
        "Deploy .NET 10 application to new IIS site or Azure slot",
        "Use DNS/load balancer to switch traffic",
        "Monitor for 48 hours before decommissioning legacy",
        "Keep legacy database backup for 30 days"
      ]
    },
    "successCriteria": {
      "functional": [
        "All 17 routes return HTTP 200",
        "CRUD operations work for Students, Courses, Instructors",
        "Paging, sorting, and filtering work on Students Index",
        "Related data loads correctly on Instructor Index"
      ],
      "performance": [
        "Response times within 10% of legacy baseline",
        "No thread pool starvation under load"
      ],
      "quality": [
        "0 System.Web references in compiled output",
        "All unit tests pass",
        "85%+ code coverage",
        "dotnet build reports 0 errors"
      ],
      "stability": [
        "Error rate below 0.1% for 48 hours in production",
        "No unhandled exceptions in Application Insights"
      ]
    },
    "riskAssessment": {
      "highRisk": [
        "EF6 to EF Core migration — data loss risk if migrations not carefully managed",
        "EF6 interceptor rewrite — logging gaps during transition"
      ],
      "mediumRisk": [
        "PagedList replacement — UI behavior differences",
        "Bootstrap 3 to 5 upgrade — CSS class changes"
      ],
      "lowRisk": [
        "ViewBag usage — fully compatible",
        "Data annotations — fully compatible",
        "Model classes — minimal changes needed"
      ]
    },
    "timeline": {
      "totalWeeks": 8,
      "phases": [
        { "phase": "Pre-Migration Assessment", "weeks": "1" },
        { "phase": "Environment Setup", "weeks": "1-2" },
        { "phase": "Core Infrastructure", "weeks": "2" },
        { "phase": "Data Layer", "weeks": "3" },
        { "phase": "Controllers", "weeks": "3-4" },
        { "phase": "Views", "weeks": "4-5" },
        { "phase": "Authentication", "weeks": "5" },
        { "phase": "Advanced Features", "weeks": "5-6" },
        { "phase": "Testing", "weeks": "6-7" },
        { "phase": "Deployment", "weeks": "7-8" }
      ]
    }
  }
}
```

---

*End of Migration Analysis Report — ContosoUniversity ASP.NET MVC 4.7 → .NET 10 Core MVC*
