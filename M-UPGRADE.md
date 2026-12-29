# M-UPGRADE: ContosoUniversity to ASP.NET Core MVC on .NET 10

## Job
- Application: Agentic mmssql db dotnet check
- Component: MSSQL db check app
- Stack: ASP.NET MVC (MVC 5.2.3), build tool MSBuild
- Current version: .NET Framework 4.7 (ASP.NET MVC 5.2.3)
- Target version: ASP.NET Core MVC on .NET 10.0 (single project, net10.0)

## Analysis summary
- Total issues 71: 17 critical, 32 high, 7 medium, 15 low
- Estimated effort 40-70 hours, migration complexity Medium, deprecated APIs found 20, breaking changes 55, compatibility score 25
- Project: 4 controllers, 22 views, 26 packages analysed

## Analysis issues
| id | severity | category | title | filePath | line |
|---|---|---|---|---|---|
| issue-1 | critical | mvc-migration | Old-style web application project (.NET Framework 4.7) must become one SDK-style web project | ContosoUniversity/ContosoUniversity.csproj | 18 |
| issue-2 | high | package-compatibility | Build-only compiler package imports in the project file | ContosoUniversity/ContosoUniversity.csproj | 3 |
| issue-3 | high | package-compatibility | EnsureNuGetPackageBuildImports target fails the build | ContosoUniversity/ContosoUniversity.csproj | 326 |
| issue-4 | critical | system-web | System.Web assembly references | ContosoUniversity/ContosoUniversity.csproj | 74 |
| issue-5 | medium | mvc-migration | Solution file lists the old project | ContosoUniversity.sln | 6 |
| issue-6 | medium | mvc-migration | AssemblyInfo.cs duplicates SDK-generated attributes | ContosoUniversity/Properties/AssemblyInfo.cs | 8 |
| issue-7 | critical | package-compatibility | Microsoft.AspNet.Mvc package has no .NET 10 build | ContosoUniversity/packages.config | 15 |
| issue-8 | critical | package-compatibility | Microsoft.AspNet.Razor package has no .NET 10 build | ContosoUniversity/packages.config | 16 |
| issue-9 | critical | package-compatibility | Microsoft.AspNet.WebPages package has no .NET 10 build | ContosoUniversity/packages.config | 18 |
| issue-10 | critical | package-compatibility | Microsoft.Web.Infrastructure package has no .NET 10 build | ContosoUniversity/packages.config | 22 |
| issue-11 | critical | package-compatibility | WebGrease package has no .NET 10 build | ContosoUniversity/packages.config | 28 |
| issue-12 | critical | package-compatibility | Antlr package has no .NET 10 build | ContosoUniversity/packages.config | 3 |
| issue-13 | critical | package-compatibility | Microsoft.AspNet.Web.Optimization package has no .NET 10 build | ContosoUniversity/packages.config | 17 |
| issue-14 | high | package-compatibility | DotNetCompilerPlatform package is build-only for the old compiler | ContosoUniversity/packages.config | 19 |
| issue-15 | high | package-compatibility | Microsoft.Net.Compilers package replaces the SDK compiler | ContosoUniversity/packages.config | 21 |
| issue-16 | high | data-access | EntityFramework 6.1.3 must move to 6.5.x | ContosoUniversity/packages.config | 5 |
| issue-17 | high | package-compatibility | PagedList package has no .NET 10 build | ContosoUniversity/packages.config | 25 |
| issue-18 | high | package-compatibility | PagedList.Mvc package depends on System.Web.Mvc | ContosoUniversity/packages.config | 26 |
| issue-19 | high | package-compatibility | Application Insights Web SDK 2.2.0 is bound to System.Web | ContosoUniversity/packages.config | 12 |
| issue-20 to issue-25 | low | package-compatibility | bootstrap, jQuery, jQuery.Validation, Unobtrusive Validation, Modernizr, Respond NuGet content must move to wwwroot | ContosoUniversity/packages.config | various |
| issue-26 | medium | configuration | appSettings of web.config are read by nothing on ASP.NET Core | ContosoUniversity/Web.config | 12 |
| issue-27 | high | system-web | Application Insights HTTP module in system.web | ContosoUniversity/Web.config | 21 |
| issue-28 | high | system-web | Managed module registered in system.webServer | ContosoUniversity/Web.config | 53 |
| issue-29 | low | configuration | assemblyBinding redirects for System.Web assemblies | ContosoUniversity/Web.config | 25 |
| issue-30 | low | configuration | system.codedom compilers section | ContosoUniversity/Web.config | 60 |
| issue-31 | medium | configuration | entityFramework configSections declaration | ContosoUniversity/Web.config | 9 |
| issue-32 | high | data-access | EF6 default LocalDB connection factory and no connection string | ContosoUniversity/Web.config | 66 |
| issue-33 | low | configuration | Web.Release.config transform | ContosoUniversity/Web.Release.config | 18 |
| issue-34 | high | mvc-migration | Views/Web.config Razor host and namespaces | ContosoUniversity/Views/Web.config | 11 |
| issue-35 | low | configuration | BlockViewHandler for the Views folder | ContosoUniversity/Views/Web.config | 29 |
| issue-36 | critical | system-web | Global.asax application declaration | ContosoUniversity/Global.asax | 5 |
| issue-37 | critical | system-web | MvcApplication : System.Web.HttpApplication with Application_Start | ContosoUniversity/Global.asax.cs | 9 |
| issue-38 | high | data-access | EF6 DbInterception registered in Application_Start | ContosoUniversity/Global.asax.cs | 18 |
| issue-39 | critical | mvc-migration | RouteConfig uses System.Web.Routing and RouteCollection | ContosoUniversity/App_Start/RouteConfig.cs | 16 |
| issue-40 | high | mvc-migration | FilterConfig registers System.Web.Mvc HandleErrorAttribute | ContosoUniversity/App_Start/FilterConfig.cs | 10 |
| issue-41 | critical | system-web | BundleConfig uses System.Web.Optimization | ContosoUniversity/App_Start/BundleConfig.cs | 11 |
| issue-42 to issue-52 | critical/high | mvc-migration | Controllers use System.Web.Mvc, [Bind(Include)], HttpStatusCodeResult/HttpNotFound, TryUpdateModel | ContosoUniversity/Controllers/*.cs | various |
| issue-53 | high | package-compatibility | ToPagedList from PagedList | ContosoUniversity/Controllers/StudentsController.cs | 65 |
| issue-54, issue-55 | medium | system-web | using System.Web in SchoolInitializer and InstructorIndexData | ContosoUniversity/DAL/SchoolInitializer.cs, ViewModels/InstructorIndexData.cs | 4 |
| issue-56 | high | data-access | SchoolContext finds its connection by convention only | ContosoUniversity/DAL/SchoolContext.cs | 7 |
| issue-57 | low | data-access | Interceptor creates SqlException through reflection on internal constructors | ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs | 44 |
| issue-58 to issue-64 | high | system-web | Styles.Render / Scripts.Render in layout and six form views | ContosoUniversity/Views/** | various |
| issue-65, issue-66 | high | package-compatibility | PagedList.Mvc namespace and Html.PagedListPager in Students/Index | ContosoUniversity/Views/Students/Index.cshtml | 2, 62 |
| issue-67 | medium | package-compatibility | ApplicationInsights.config is not read by ASP.NET Core | ContosoUniversity/ApplicationInsights.config | 1 |
| issue-68 to issue-71 | low | mvc-migration | Content, fonts, PagedList.css and Scripts must move to wwwroot | ContosoUniversity/Content, fonts, Scripts | 0 |

Each issue's description and remediation is in /.transform-job/input/analysis-report.json.

## Dependencies
- Incompatible: the System.Web-era packages listed in issues 7 to 15 (no .NET 10 build), PagedList and PagedList.Mvc, Application Insights Web 2.2.0 family.
- Upgradeable: Newtonsoft.Json 6.0.4 (not used by any code, dropped), EntityFramework 6.1.3 (to 6.5.1).
- Build tool: old MSBuild non-SDK project with web project type GUIDs; now an SDK-style Microsoft.NET.Sdk.Web project built with dotnet build.

## Transformation summary
- updatesCompleted: 19
- updatesFailed: 1
- filesModified: 81
- successRate: 95
- Description: single project migrated in place to net10.0 with ASP.NET Core MVC, EF6 6.5.1 kept, X.PagedList, appsettings.json, wwwroot static files; build is green; no test project exists; application started with no database.

## Changes made
- Old csproj replaced by an SDK-style net10.0 web project (ContosoUniversity/ContosoUniversity.csproj, Critical, mvc-migration; issues 1, 2, 3, 4, 6): `<TargetFrameworkVersion>v4.7</TargetFrameworkVersion>` became `<Project Sdk="Microsoft.NET.Sdk.Web">` with `<TargetFramework>net10.0</TargetFramework>`.
- System.Web-era packages removed, packages.config deleted (Critical, package-compatibility; issues 7 to 15).
- EntityFramework 6.5.1 with System.Data.SqlClient 4.9.0 (ContosoUniversity.csproj, High, data-access; issue 16).
- PagedList replaced by X.PagedList / X.PagedList.Mvc.Core (Views/Students/Index.cshtml, High; issues 17, 18, 53, 65, 66): `@using PagedList.Mvc;` became `@using X.PagedList.Mvc.Core;`.
- Application Insights moved to Microsoft.ApplicationInsights.AspNetCore, registered only when a connection string is set (Program.cs, High; issues 19, 27, 28, 67).
- Static files moved to wwwroot at the same URLs (wwwroot/Content, Scripts, fonts, favicon.ico; Low; issues 20 to 25, 68 to 71).
- Web.config, Web.Debug/Release.config, Views/Web.config replaced by appsettings.json (Medium, configuration; issues 26, 29, 30, 31, 33, 35).
- Connection string in appsettings.json and `SchoolContext(string connectionString)`; context created per request by DI (DAL/SchoolContext.cs, Program.cs, High; issues 32, 56).
- Solution file uses the SDK-style C# project type GUID (ContosoUniversity.sln, Medium; issue 5).
- Views/_ViewImports.cshtml replaces Views/Web.config namespaces (High; issue 34).
- Global.asax, RouteConfig, FilterConfig, BundleConfig moved into Program.cs: `app.MapControllerRoute(name: "Default", pattern: "{controller=Home}/{action=Index}/{id?}")`, `app.UseExceptionHandler("/Home/Error")`, new HomeController.Error (Critical; issues 36, 37, 39, 40, 41).
- EF6 interceptors registered with `AddInterceptor(...)` in DAL/SchoolConfiguration.cs (High; issue 38).
- Four controllers ported to Microsoft.AspNetCore.Mvc (Critical; issues 42, 43, 46, 49); `[Bind("CourseID,Title,Credits,DepartmentID")]` (High; issues 44, 47, 50); `BadRequest()` / `NotFound()` (High; issues 45, 48, 51); `await TryUpdateModelAsync(studentToUpdate, "",` (High; issue 52).
- Unused `using System.Web;` removed (Medium; issues 54, 55).
- Interceptor reflection lookup made tolerant of constructor shape (Low; issue 57); not run here, it needs a database.
- Styles.Render / Scripts.Render replaced by link/script tags and `<partial name="_ValidationScriptsPartial" />` (High; issues 58 to 64).

## Changes not made
- Started with no database (ContosoUniversity/Program.cs, Medium, runtime-verification): 0 tests exist. The app started ("start check: running"); /, /Home/Contact, /Students/Create, /Instructor/Create and static files answered 200 with the layout; pages reading data answered 500 only with 'System.PlatformNotSupportedException: LocalDB is not supported on this platform.' Data pages, posts, paging, interceptors and telemetry were not run here. Suggested approach: run against the real SQL Server / LocalDB and exercise each page. Issue ids: none.

## Files changed
- Modified: ContosoUniversity.sln, ContosoUniversity/ContosoUniversity.csproj, Controllers (4), DAL/SchoolConfiguration.cs, SchoolContext.cs, SchoolInitializer.cs, SchoolInterceptorTransientErrors.cs, ViewModels/InstructorIndexData.cs, Views/Shared/_Layout.cshtml, Views/Course/Create and Edit, Views/Instructor/Create and Edit, Views/Students/Create, Edit and Index.
- Added: ContosoUniversity/Program.cs, appsettings.json, appsettings.Development.json, Views/_ViewImports.cshtml, Views/Shared/_ValidationScriptsPartial.cshtml, wwwroot/ (Content, Scripts, fonts, favicon.ico moved from the project root), M-UPGRADE.md.
- Deleted: Global.asax, Global.asax.cs, Web.config, Web.Debug.config, Web.Release.config, Views/Web.config, packages.config, ApplicationInsights.config, Properties/AssemblyInfo.cs, App_Start/*, the old Content/Scripts/fonts/favicon locations, and the Scripts intellisense and vsdoc files.

## Build, tests and target
- dotnet build ContosoUniversity.sln: compiles, 0 warnings, 0 errors. Nothing was left out of the compile.
- Tests: the repository has no test project; 0 tests ran.
- Target check: the one project names net10.0.
- Start check: see Changes not made. Not run here: anything that needs a database, form posts, Application Insights telemetry.

## After the upgrade
- Set ConnectionStrings:SchoolContext to the real SQL Server (the default names LocalDB, Windows only); add Encrypt/TrustServerCertificate if the server needs them.
- Set ApplicationInsights:ConnectionString to switch telemetry on.
- Replacements for removed APIs: System.Web.Mvc to Microsoft.AspNetCore.Mvc, Global.asax/RouteConfig/FilterConfig to Program.cs, bundles to plain tags, PagedList to X.PagedList, Application Insights Web SDK to the ASP.NET Core SDK.
- The layout still links to /Department, which has no controller (as before).
