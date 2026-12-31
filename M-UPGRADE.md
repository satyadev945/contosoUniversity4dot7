# M-UPGRADE: Agentic dotnet mssql db test

## Job

- Application: Agentic dotnet mssql db test
- Component: Test dotnet db check
- Stack: ASP.NET MVC
- Build tool: MSBuild
- Current version: ASP.NET MVC 5.2.3 on .NET Framework 4.7
- Target version: ASP.NET Core MVC on .NET 10.0

## Analysis summary

- totalIssues: 79
- criticalIssues: 11
- highIssues: 53
- mediumIssues: 11
- lowIssues: 4
- estimatedEffort: 50-80 hours
- migrationComplexity: Complex
- deprecatedApisFound: 40
- breakingChanges: 70
- compatibilityScore: 10

## Analysis issues

### issue-1 (critical, mvc-migration): Old-style web application project targets .NET Framework 4.7

- filePath: ContosoUniversity/ContosoUniversity.csproj
- lineNumber: 18
- description: The project is a non-SDK web application project on .NET Framework v4.7 that cannot build with the .NET 10 SDK as net10.0.
- remediation: Rewrite ContosoUniversity.csproj as an SDK-style Microsoft.NET.Sdk.Web project with <TargetFramework>net10.0</TargetFramework> and replace every Reference/HintPath item with a PackageReference and let the SDK glob the Compile, Views and Migrations .resx EmbeddedResource items and move Content, Scripts, fonts and favicon.ico into wwwroot (keeping the folder layout so url(../fonts/...) in bootstrap.css still resolves) and keep the single project listed in ContosoUniversity.sln and do not enable Nullable or ImplicitUsings.

### issue-2 (high, project-configuration): Web project type GUIDs and IIS Express settings

- filePath: ContosoUniversity/ContosoUniversity.csproj
- lineNumber: 13
- description: ProjectTypeGuids marks the project as a classic ASP.NET MVC 5 web application, which the SDK-style project does not use and which breaks loading in the .NET 10 toolchain.
- remediation: Remove ProjectTypeGuids, OutputType Library, UseIISExpress and the ProjectExtensions WebProjectProperties block and add Properties/launchSettings.json for local debugging.

### issue-3 (high, project-configuration): WebApplication.targets import and AspNetCompiler build target

- filePath: ContosoUniversity/ContosoUniversity.csproj
- lineNumber: 303
- description: The project imports Microsoft.WebApplication.targets from Visual Studio and defines an AspNetCompiler target, none of which exist for an SDK-style .NET 10 build.
- remediation: Remove the Microsoft.WebApplication.targets imports (lines 303-304) and the MvcBuildViews property (line 19) and the MvcBuildViews AspNetCompiler target (line 305) because the Razor SDK compiles views during dotnet build.

### issue-4 (high, package-compatibility): EnsureNuGetPackageBuildImports target requires packages folder

- filePath: ContosoUniversity/ContosoUniversity.csproj
- lineNumber: 326
- description: The target raises a build error when ..\packages\Microsoft.Net.Compilers and DotNetCompilerPlatform props files are missing, which they are when restoring through PackageReference.
- remediation: Delete the EnsureNuGetPackageBuildImports target (lines 326-332) and the two build-props imports at lines 3-4 when converting to the SDK-style project.

### issue-5 (critical, system-web): References to System.Web assemblies

- filePath: ContosoUniversity/ContosoUniversity.csproj
- lineNumber: 74
- description: The project references System.Web, System.Web.Extensions, System.Web.Routing, System.Web.Abstractions, System.Web.DynamicData, System.Web.Services and System.Web.Entity, none of which exist on .NET 10.
- remediation: Remove all System.Web* Reference items (lines 62-82) and System.EnterpriseServices and System.Web.Mvc/Helpers/Razor/WebPages/Optimization HintPath references and use the Microsoft.NET.Sdk.Web shared framework Microsoft.AspNetCore.App instead.

### issue-6 (high, package-compatibility): packages.config must become PackageReference items

- filePath: ContosoUniversity/packages.config
- lineNumber: 0
- description: packages.config with net452 targets is not read by an SDK-style net10.0 project, so no package is restored.
- remediation: Delete packages.config and add PackageReference items with explicit versions for EntityFramework 6.5.x and Newtonsoft.Json and the PagedList replacement and Microsoft.ApplicationInsights.AspNetCore and move the client-side packages jQuery 1.10.2, jQuery.Validation 1.11.1, Microsoft.jQuery.Unobtrusive.Validation 3.2.3, bootstrap 3.0.0, Modernizr 2.6.2 and Respond 1.2.0 into wwwroot (copied or through LibMan) at the same versions and delete the ..\packages folder references.

### issue-7 (critical, package-compatibility): Microsoft.AspNet.Mvc 5.2.3 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 15
- description: Microsoft.AspNet.Mvc (System.Web.Mvc) is a net45 package that does not restore or run on .NET 10.
- remediation: Remove the package and use the Microsoft.AspNetCore.Mvc types of the Microsoft.NET.Sdk.Web shared framework and port controllers, filters and views to them.

### issue-8 (critical, package-compatibility): Microsoft.AspNet.Razor 3.2.3 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 16
- description: The System.Web.Razor engine is replaced by the Razor SDK and the package does not restore for net10.0.
- remediation: Remove the package and let the Razor SDK of Microsoft.NET.Sdk.Web compile the .cshtml views.

### issue-9 (critical, package-compatibility): Microsoft.AspNet.WebPages 3.2.3 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 18
- description: System.Web.WebPages, System.Web.Helpers and WebPages.Deployment depend on System.Web and do not restore for net10.0.
- remediation: Remove the package and remove the webpages:Version and webpages:Enabled appSettings.

### issue-10 (high, package-compatibility): Microsoft.AspNet.Web.Optimization 1.1.3 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 17
- description: System.Web.Optimization depends on System.Web and does not restore for net10.0.
- remediation: Remove the package and serve the files from wwwroot through UseStaticFiles and add LigerShark.WebOptimizer.Core only if bundling and minification are still wanted.

### issue-11 (high, package-compatibility): WebGrease 1.5.2 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 28
- description: WebGrease is a .NET Framework-only minifier used by System.Web.Optimization and does not restore for net10.0.
- remediation: Remove the package and its bindingRedirect.

### issue-12 (high, package-compatibility): Antlr 3.4.1.9004 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 3
- description: Antlr3.Runtime here is a .NET Framework-only dependency of WebGrease and does not restore for net10.0.
- remediation: Remove the package and the Antlr3.Runtime HintPath reference in ContosoUniversity.csproj.

### issue-13 (high, package-compatibility): Microsoft.Web.Infrastructure 1.0.0.0 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 22
- description: Microsoft.Web.Infrastructure is a System.Web helper assembly that does not restore for net10.0.
- remediation: Remove the package and its HintPath reference.

### issue-14 (medium, package-compatibility): DotNetCompilerPlatform build-only package

- filePath: ContosoUniversity/packages.config
- lineNumber: 19
- description: Microsoft.CodeDom.Providers.DotNetCompilerPlatform supports only the System.Web runtime compiler and its props import fails the build when the package is not in the packages folder.
- remediation: Remove the package and the props import at ContosoUniversity.csproj line 3 and the system.codedom section of Web.config.

### issue-15 (medium, package-compatibility): Microsoft.Net.Compilers 1.3.2 old compiler package

- filePath: ContosoUniversity/packages.config
- lineNumber: 21
- description: The package pins the C# 6 compiler through a props import, which stops the .NET 10 SDK compiler from being used and fails when the packages folder is absent.
- remediation: Remove the package and the props import at ContosoUniversity.csproj line 4.

### issue-16 (high, data-access): EntityFramework 6.1.3 must move to 6.5.x

- filePath: ContosoUniversity/packages.config
- lineNumber: 5
- description: EntityFramework 6.1.3 only ships net40/net45 assemblies (HintPath lib\net45), which do not restore for net10.0 and 6.5.x is the line that runs on modern .NET.
- remediation: Add <PackageReference Include="EntityFramework" Version="6.5.1" /> and remove the EntityFramework and EntityFramework.SqlServer HintPath references (csproj lines 48-53) and keep the code-first models, SchoolContext and the EF6 migrations as they are with no EF Core port and no database change.

### issue-17 (high, package-compatibility): Application Insights Web SDK is bound to System.Web

- filePath: ContosoUniversity/packages.config
- lineNumber: 12
- description: Microsoft.ApplicationInsights.Web 2.2.0 (with WindowsServer, TelemetryChannel, DependencyCollector and PerfCounterCollector 2.2.0, all net45) is an HTTP module package and does not run on ASP.NET Core.
- remediation: Remove Microsoft.ApplicationInsights, .DependencyCollector, .PerfCounterCollector, .Web, .WindowsServer and .WindowsServer.TelemetryChannel (lines 8-14 and their csproj HintPath items) and add Microsoft.ApplicationInsights.AspNetCore and call builder.Services.AddApplicationInsightsTelemetry() in Program.cs.

### issue-18 (medium, package-compatibility): Application Insights Agent.Intercept has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 9
- description: Microsoft.ApplicationInsights.Agent.Intercept 2.0.6 is a net45-only helper for the System.Web module and does not restore for net10.0.
- remediation: Remove the package and its HintPath reference at ContosoUniversity.csproj line 134.

### issue-19 (high, package-compatibility): PagedList 1.17.0.0 has no .NET 10 build

- filePath: ContosoUniversity/packages.config
- lineNumber: 25
- description: PagedList 1.17.0.0 only has a net40 assembly (lib\net40) and does not restore for net10.0.
- remediation: Replace the package with X.PagedList (netstandard build, same IPagedList and ToPagedList API) and change using PagedList; to using X.PagedList; in the code.

### issue-20 (high, package-compatibility): PagedList.Mvc 4.5.0.0 depends on System.Web.Mvc

- filePath: ContosoUniversity/packages.config
- lineNumber: 26
- description: PagedList.Mvc 4.5.0.0 (net40) extends System.Web.Mvc HtmlHelper and does not work with ASP.NET Core.
- remediation: Replace the package with X.PagedList.Mvc.Core and move Content/PagedList.css to wwwroot and keep the pager markup and CSS classes.

### issue-21 (critical, mvc-migration): Global.asax application file

- filePath: ContosoUniversity/Global.asax
- lineNumber: 5
- description: Global.asax with <%@ Application %> is hosted by System.Web and is ignored by ASP.NET Core, so the startup code never runs.
- remediation: Delete Global.asax and Global.asax.cs and create Program.cs with WebApplication.CreateBuilder, AddControllersWithViews, UseStaticFiles, UseRouting, UseAuthorization and MapControllerRoute for the Default route.

### issue-22 (critical, system-web): MvcApplication derives from System.Web.HttpApplication

- filePath: ContosoUniversity/Global.asax.cs
- lineNumber: 9
- description: System.Web.HttpApplication does not exist on .NET 10, so the class does not compile.
- remediation: Delete the MvcApplication class and move Application_Start work into Program.cs and remove the using System.Web.Mvc, System.Web.Optimization and System.Web.Routing lines.

### issue-23 (medium, mvc-migration): AreaRegistration.RegisterAllAreas call

- filePath: ContosoUniversity/Global.asax.cs
- lineNumber: 13
- description: AreaRegistration is System.Web.Mvc and does not exist in ASP.NET Core.
- remediation: Remove the call because the project has no Areas folder and add [Area] attributes and MapAreaControllerRoute only if areas are added later.

### issue-24 (high, mvc-migration): Global filter registration through GlobalFilters

- filePath: ContosoUniversity/Global.asax.cs
- lineNumber: 14
- description: GlobalFilters.Filters and FilterConfig.RegisterGlobalFilters are System.Web.Mvc types that do not exist in ASP.NET Core.
- remediation: Delete the call and register global filters in Program.cs with AddControllersWithViews(options => options.Filters.Add(...)) and add app.UseExceptionHandler("/Home/Error") in place of the HandleError filter.

### issue-25 (high, mvc-migration): Route registration through RouteTable

- filePath: ContosoUniversity/Global.asax.cs
- lineNumber: 15
- description: RouteTable.Routes is System.Web.Routing and does not exist in ASP.NET Core.
- remediation: Delete the call and add app.UseRouting() and app.MapControllerRoute(name: "default", pattern: "{controller=Home}/{action=Index}/{id?}") in Program.cs.

### issue-26 (high, mvc-migration): Bundle registration through BundleTable

- filePath: ContosoUniversity/Global.asax.cs
- lineNumber: 16
- description: BundleTable.Bundles is System.Web.Optimization and does not exist on .NET 10.
- remediation: Delete the call and add app.UseStaticFiles() in Program.cs so files under wwwroot are served.

### issue-27 (medium, data-access): EF6 interceptor SchoolInterceptorTransientErrors registered in Application_Start

- filePath: ContosoUniversity/Global.asax.cs
- lineNumber: 17
- description: DbInterception.Add is called from Application_Start, which does not run on ASP.NET Core, so the interceptor would never be registered.
- remediation: Register the interceptor in the SchoolConfiguration DbConfiguration constructor with AddInterceptor(new SchoolInterceptorTransientErrors()) or in Program.cs before the first context use and delete this line.

### issue-28 (medium, data-access): EF6 interceptor SchoolInterceptorLogging registered in Application_Start

- filePath: ContosoUniversity/Global.asax.cs
- lineNumber: 18
- description: DbInterception.Add is called from Application_Start, which does not run on ASP.NET Core, so SQL command logging stops.
- remediation: Register the interceptor in the SchoolConfiguration DbConfiguration constructor with AddInterceptor(new SchoolInterceptorLogging()) and delete this line.

### issue-29 (low, mvc-migration): IgnoreRoute for .axd resources

- filePath: ContosoUniversity/App_Start/RouteConfig.cs
- lineNumber: 14
- description: RouteCollection.IgnoreRoute is System.Web.Routing and does not exist in ASP.NET Core.
- remediation: Delete the line because ASP.NET Core serves no .axd handlers and delete RouteConfig.cs once its default route is in Program.cs.

### issue-30 (high, mvc-migration): Default route uses MapRoute and UrlParameter.Optional

- filePath: ContosoUniversity/App_Start/RouteConfig.cs
- lineNumber: 16
- description: RouteCollection.MapRoute and UrlParameter.Optional are System.Web.Mvc types missing in ASP.NET Core.
- remediation: Add app.MapControllerRoute(name: "Default", pattern: "{controller=Home}/{action=Index}/{id?}") in Program.cs after UseRouting and delete RouteConfig.cs so the URLs /Students, /Course and /Instructor stay the same.

### issue-31 (high, mvc-migration): Global HandleErrorAttribute filter

- filePath: ContosoUniversity/App_Start/FilterConfig.cs
- lineNumber: 10
- description: GlobalFilterCollection and HandleErrorAttribute are System.Web.Mvc types missing in ASP.NET Core, and the Views/Shared/Error.cshtml page would no longer be shown.
- remediation: Delete FilterConfig.cs and add app.UseExceptionHandler("/Home/Error") with an Error action returning View() in HomeController and keep Views/Shared/Error.cshtml.

### issue-32 (high, static-files): jQuery script bundle

- filePath: ContosoUniversity/App_Start/BundleConfig.cs
- lineNumber: 11
- description: ScriptBundle comes from System.Web.Optimization, which does not exist on .NET 10, and the {version} wildcard picks Scripts/jquery-1.10.2.js.
- remediation: Copy Scripts/jquery-1.10.2.js and jquery-1.10.2.min.js to wwwroot/Scripts and reference them with a script tag in _Layout.cshtml (minified file outside Development) and delete BundleConfig.cs.

### issue-33 (high, static-files): jQuery validation script bundle

- filePath: ContosoUniversity/App_Start/BundleConfig.cs
- lineNumber: 14
- description: ScriptBundle comes from System.Web.Optimization, which does not exist on .NET 10, and the jquery.validate* wildcard has to be expanded by hand.
- remediation: Copy Scripts/jquery.validate.js and jquery.validate.unobtrusive.js (and .min versions) to wwwroot/Scripts and add them as script tags in a _ValidationScriptsPartial.cshtml in that order (validate before unobtrusive) and exclude the -vsdoc file.

### issue-34 (high, static-files): Modernizr script bundle

- filePath: ContosoUniversity/App_Start/BundleConfig.cs
- lineNumber: 19
- description: ScriptBundle comes from System.Web.Optimization, which does not exist on .NET 10.
- remediation: Copy Scripts/modernizr-2.6.2.js to wwwroot/Scripts and reference it with a script tag in the head of _Layout.cshtml.

### issue-35 (high, static-files): Bootstrap script bundle

- filePath: ContosoUniversity/App_Start/BundleConfig.cs
- lineNumber: 22
- description: ScriptBundle comes from System.Web.Optimization, which does not exist on .NET 10, and the bundle order bootstrap.js then respond.js must be kept.
- remediation: Copy Scripts/bootstrap.js, bootstrap.min.js, respond.js and respond.min.js to wwwroot/Scripts and add script tags in that order at the end of _Layout.cshtml.

### issue-36 (high, static-files): CSS style bundle

- filePath: ContosoUniversity/App_Start/BundleConfig.cs
- lineNumber: 26
- description: StyleBundle comes from System.Web.Optimization, which does not exist on .NET 10, and the stylesheets are not served from outside wwwroot.
- remediation: Copy Content/bootstrap.css, bootstrap.min.css, Site.css and PagedList.css to wwwroot/Content and the fonts folder to wwwroot/fonts and link bootstrap.css then Site.css in _Layout.cshtml.

### issue-37 (critical, mvc-migration): CourseController uses System.Web.Mvc

- filePath: ContosoUniversity/Controllers/CourseController.cs
- lineNumber: 8
- description: CourseController derives from System.Web.Mvc.Controller and returns ActionResult, which do not exist in ASP.NET Core.
- remediation: Replace using System.Web and System.Web.Mvc with using Microsoft.AspNetCore.Mvc and using Microsoft.AspNetCore.Mvc.Rendering (for SelectList) and change ActionResult to IActionResult and keep the action names, routes and attribute names.

### issue-38 (critical, mvc-migration): HomeController uses System.Web.Mvc

- filePath: ContosoUniversity/Controllers/HomeController.cs
- lineNumber: 7
- description: HomeController derives from System.Web.Mvc.Controller and returns ActionResult, which do not exist in ASP.NET Core.
- remediation: Replace using System.Web and System.Web.Mvc with using Microsoft.AspNetCore.Mvc and change ActionResult to IActionResult and add an Error action returning View() for UseExceptionHandler.

### issue-39 (critical, mvc-migration): InstructorController uses System.Web.Mvc

- filePath: ContosoUniversity/Controllers/InstructorController.cs
- lineNumber: 8
- description: InstructorController derives from System.Web.Mvc.Controller and returns ActionResult, which do not exist in ASP.NET Core.
- remediation: Replace using System.Web and System.Web.Mvc with using Microsoft.AspNetCore.Mvc and using Microsoft.AspNetCore.Mvc.Rendering (for SelectList) and change ActionResult to IActionResult and keep the Include(i => i.Courses.Select(...)) calls from System.Data.Entity.

### issue-40 (critical, mvc-migration): StudentsController uses System.Web.Mvc

- filePath: ContosoUniversity/Controllers/StudentsController.cs
- lineNumber: 8
- description: StudentsController derives from System.Web.Mvc.Controller and returns ActionResult, which do not exist in ASP.NET Core.
- remediation: Replace using System.Web and System.Web.Mvc with using Microsoft.AspNetCore.Mvc and change ActionResult to IActionResult and keep the Students routes and action names.

### issue-41 (high, mvc-migration): CourseController.Details uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/CourseController.cs
- lineNumber: 30
- description: HttpStatusCodeResult (line 30) and HttpNotFound() (line 35) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-42 (high, mvc-migration): CourseController.Edit GET uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/CourseController.cs
- lineNumber: 70
- description: HttpStatusCodeResult (line 70) and HttpNotFound() (line 75) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-43 (high, mvc-migration): CourseController.Delete GET uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/CourseController.cs
- lineNumber: 103
- description: HttpStatusCodeResult (line 103) and HttpNotFound() (line 108) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-44 (high, mvc-migration): InstructorController.Details uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/InstructorController.cs
- lineNumber: 60
- description: HttpStatusCodeResult (line 60) and HttpNotFound() (line 65) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-45 (high, mvc-migration): InstructorController.Edit GET uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/InstructorController.cs
- lineNumber: 100
- description: HttpStatusCodeResult (line 100) and HttpNotFound() (line 105) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-46 (high, mvc-migration): InstructorController.Delete GET uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/InstructorController.cs
- lineNumber: 133
- description: HttpStatusCodeResult (line 133) and HttpNotFound() (line 138) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-47 (high, mvc-migration): StudentsController.Details uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/StudentsController.cs
- lineNumber: 73
- description: HttpStatusCodeResult (line 73) and HttpNotFound() (line 78) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-48 (high, mvc-migration): StudentsController.Edit uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/StudentsController.cs
- lineNumber: 120
- description: HttpStatusCodeResult (lines 120 and 139) and HttpNotFound() (line 125) do not exist in ASP.NET Core MVC.
- remediation: Replace both HttpStatusCodeResult returns (lines 120 and 139) with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-49 (high, mvc-migration): StudentsController.Delete GET uses HttpStatusCodeResult and HttpNotFound

- filePath: ContosoUniversity/Controllers/StudentsController.cs
- lineNumber: 165
- description: HttpStatusCodeResult (line 165) and HttpNotFound() (line 174) do not exist in ASP.NET Core MVC.
- remediation: Replace with return BadRequest() and replace HttpNotFound() with NotFound() and keep the 400 and 404 status codes.

### issue-50 (high, mvc-migration): Bind(Include=...) on CourseController.Create

- filePath: ContosoUniversity/Controllers/CourseController.cs
- lineNumber: 52
- description: ASP.NET Core BindAttribute has no settable Include property, so [Bind(Include = ...)] does not compile.
- remediation: Change to [Bind("CourseID,Title,Credits,DepartmentID")] with the same field list so the posted form fields stay the same.

### issue-51 (high, mvc-migration): Bind(Include=...) on CourseController.Edit

- filePath: ContosoUniversity/Controllers/CourseController.cs
- lineNumber: 86
- description: ASP.NET Core BindAttribute has no settable Include property, so [Bind(Include = ...)] does not compile.
- remediation: Change to [Bind("CourseID,Title,Credits,DepartmentID")] with the same field list so the posted form fields stay the same.

### issue-52 (high, mvc-migration): Bind(Include=...) on InstructorController.Create

- filePath: ContosoUniversity/Controllers/InstructorController.cs
- lineNumber: 82
- description: ASP.NET Core BindAttribute has no settable Include property, so [Bind(Include = ...)] does not compile.
- remediation: Change to [Bind("ID,LastName,FirstMidName,HireDate")] with the same field list so the posted form fields stay the same.

### issue-53 (high, mvc-migration): Bind(Include=...) on InstructorController.Edit

- filePath: ContosoUniversity/Controllers/InstructorController.cs
- lineNumber: 116
- description: ASP.NET Core BindAttribute has no settable Include property, so [Bind(Include = ...)] does not compile.
- remediation: Change to [Bind("ID,LastName,FirstMidName,HireDate")] with the same field list so the posted form fields stay the same.

### issue-54 (high, mvc-migration): Bind(Include=...) on StudentsController.Create

- filePath: ContosoUniversity/Controllers/StudentsController.cs
- lineNumber: 94
- description: ASP.NET Core BindAttribute has no settable Include property, so [Bind(Include = ...)] does not compile.
- remediation: Change to [Bind("LastName,FirstMidName,EnrollmentDate")] with the same field list so the posted form fields stay the same.

### issue-55 (high, mvc-migration): Synchronous TryUpdateModel with property whitelist

- filePath: ContosoUniversity/Controllers/StudentsController.cs
- lineNumber: 142
- description: TryUpdateModel(model, prefix, string[]) does not exist in ASP.NET Core, where model updating is asynchronous.
- remediation: Make EditPost async returning Task<IActionResult> and call await TryUpdateModelAsync(studentToUpdate, "", s => s.LastName, s => s.FirstMidName, s => s.EnrollmentDate) to keep the same overposting whitelist.

### issue-56 (high, package-compatibility): PagedList usage in StudentsController

- filePath: ContosoUniversity/Controllers/StudentsController.cs
- lineNumber: 65
- description: using PagedList and ToPagedList come from the net40 PagedList package, which has no .NET 10 build.
- remediation: Change using PagedList; (line 11) to using X.PagedList; and add using X.PagedList.Extensions if the X.PagedList version in use needs it and keep ToPagedList(pageNumber, pageSize) with pageSize 3.

### issue-57 (medium, system-web): using System.Web in SchoolInitializer

- filePath: ContosoUniversity/DAL/SchoolInitializer.cs
- lineNumber: 4
- description: The System.Web namespace does not exist on .NET 10, so the using directive fails to compile.
- remediation: Delete the using System.Web; line and keep the DropCreateDatabaseIfModelChanges seed code unused and unregistered as it is today.

### issue-58 (medium, system-web): using System.Web in InstructorIndexData

- filePath: ContosoUniversity/ViewModels/InstructorIndexData.cs
- lineNumber: 4
- description: The System.Web namespace does not exist on .NET 10, so the using directive fails to compile.
- remediation: Delete the using System.Web; line.

### issue-59 (low, data-access): Reflection into SqlException internals in the test interceptor

- filePath: ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs
- lineNumber: 44
- description: SchoolInterceptorTransientErrors builds a SqlException through non-public constructors of System.Data.SqlClient, whose parameter counts differ in the SqlClient that EF 6.5 uses on .NET 10, so Single() throws when the %Throw% test search runs.
- remediation: Add the System.Data.SqlClient package (or move to Microsoft.Data.SqlClient with the namespace change) and adjust the constructor lookups at lines 44 and 51 to the SqlClient version in use or drop this test-only interceptor and its registration.

### issue-60 (high, configuration): entityFramework section and LocalDB default connection factory in web.config

- filePath: ContosoUniversity/Web.config
- lineNumber: 66
- description: The <entityFramework> section (defaultConnectionFactory mssqllocaldb, providers) is read from web.config, which ASP.NET Core does not read, and no connectionStrings exist, so SchoolContext has no connection on .NET 10.
- remediation: Put the connection string in appsettings.json under ConnectionStrings:SchoolContext (Initial Catalog=ContosoUniversity.DAL.SchoolContext to reach the existing database) and give SchoolContext a constructor taking the connection string that calls base(connectionString) and register it with AddScoped and add SetDefaultConnectionFactory/SetProviderServices for System.Data.SqlClient in the SchoolConfiguration DbConfiguration and remove the entityFramework configSection (lines 7-10 and 66-80); this needs no database change (no table or column changes) and the existing __MigrationHistory and EF6 migrations stay as they are.

### issue-61 (high, system-web): Application Insights HTTP module in system.web httpModules

- filePath: ContosoUniversity/Web.config
- lineNumber: 21
- description: <httpModules> registers a System.Web IHttpModule that ASP.NET Core never loads.
- remediation: Delete the httpModules element and enable telemetry with AddApplicationInsightsTelemetry() in Program.cs.

### issue-62 (medium, system-web): Application Insights module in system.webServer modules

- filePath: ContosoUniversity/Web.config
- lineNumber: 55
- description: The IIS integrated-mode <modules> entry points at a System.Web module assembly that no longer ships, so the published web.config would fail to load it.
- remediation: Delete the system.webServer modules and validation elements (lines 53-59) and the runtime assemblyBinding, system.codedom and system.web compilation/httpRuntime sections and let dotnet publish generate the ASP.NET Core Module web.config for IIS.

### issue-63 (high, mvc-migration): Views/Web.config namespaces and BlockViewHandler

- filePath: ContosoUniversity/Views/Web.config
- lineNumber: 0
- description: Views/Web.config configures System.Web.Mvc.WebViewPage, the default namespaces (System.Web.Mvc, Ajax, Html, Optimization, Routing, ContosoUniversity) and a System.Web.HttpNotFoundHandler, none of which ASP.NET Core reads.
- remediation: Delete Views/Web.config and add Views/_ViewImports.cshtml with @using ContosoUniversity and @using ContosoUniversity.Models and @addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers and the Razor SDK blocks direct view access by itself.

### issue-64 (low, configuration): Release web.config transform

- filePath: ContosoUniversity/Web.Release.config
- lineNumber: 16
- description: Web.Release.config removes the compilation debug attribute through an XDT transform that ASP.NET Core does not apply.
- remediation: Delete Web.Release.config and publish with the Release configuration, with an appsettings.Production.json added only if production settings are needed.

### issue-65 (low, configuration): Debug web.config transform

- filePath: ContosoUniversity/Web.Debug.config
- lineNumber: 0
- description: Web.Debug.config holds only sample XDT transforms that ASP.NET Core does not apply.
- remediation: Delete Web.Debug.config and add appsettings.Development.json only if development settings are needed.

### issue-66 (medium, system-web): ApplicationInsights.config uses System.Web telemetry modules

- filePath: ContosoUniversity/ApplicationInsights.config
- lineNumber: 0
- description: ApplicationInsights.config lists Microsoft.AI.Web initializers and System.Web handlers that do not exist on ASP.NET Core and is not read by the ASP.NET Core SDK.
- remediation: Delete ApplicationInsights.config and set the connection string in appsettings.json under ApplicationInsights:ConnectionString and read an instrumentation key from the existing Azure resource, with no database change.

### issue-67 (high, static-files): Styles.Render in layout

- filePath: ContosoUniversity/Views/Shared/_Layout.cshtml
- lineNumber: 7
- description: Styles.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <link rel="stylesheet" href="~/Content/bootstrap.css" /> and <link rel="stylesheet" href="~/Content/Site.css" /> in that order.

### issue-68 (high, static-files): Scripts.Render modernizr in layout

- filePath: ContosoUniversity/Views/Shared/_Layout.cshtml
- lineNumber: 8
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <script src="~/Scripts/modernizr-2.6.2.js"></script>.

### issue-69 (high, static-files): Scripts.Render jquery in layout

- filePath: ContosoUniversity/Views/Shared/_Layout.cshtml
- lineNumber: 41
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <script src="~/Scripts/jquery-1.10.2.js"></script>.

### issue-70 (high, static-files): Scripts.Render bootstrap in layout

- filePath: ContosoUniversity/Views/Shared/_Layout.cshtml
- lineNumber: 42
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with script tags for ~/Scripts/bootstrap.js and then ~/Scripts/respond.js.

### issue-71 (high, static-files): Scripts.Render jqueryval in Course/Create

- filePath: ContosoUniversity/Views/Course/Create.cshtml
- lineNumber: 63
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <partial name="_ValidationScriptsPartial" /> that holds the jquery.validate and jquery.validate.unobtrusive script tags.

### issue-72 (high, static-files): Scripts.Render jqueryval in Course/Edit

- filePath: ContosoUniversity/Views/Course/Edit.cshtml
- lineNumber: 57
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <partial name="_ValidationScriptsPartial" /> that holds the jquery.validate and jquery.validate.unobtrusive script tags.

### issue-73 (high, static-files): Scripts.Render jqueryval in Instructor/Create

- filePath: ContosoUniversity/Views/Instructor/Create.cshtml
- lineNumber: 55
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <partial name="_ValidationScriptsPartial" /> that holds the jquery.validate and jquery.validate.unobtrusive script tags.

### issue-74 (high, static-files): Scripts.Render jqueryval in Instructor/Edit

- filePath: ContosoUniversity/Views/Instructor/Edit.cshtml
- lineNumber: 57
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <partial name="_ValidationScriptsPartial" /> that holds the jquery.validate and jquery.validate.unobtrusive script tags.

### issue-75 (high, static-files): Scripts.Render jqueryval in Students/Create

- filePath: ContosoUniversity/Views/Students/Create.cshtml
- lineNumber: 55
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <partial name="_ValidationScriptsPartial" /> that holds the jquery.validate and jquery.validate.unobtrusive script tags.

### issue-76 (high, static-files): Scripts.Render jqueryval in Students/Edit

- filePath: ContosoUniversity/Views/Students/Edit.cshtml
- lineNumber: 57
- description: Scripts.Render is System.Web.Optimization and does not exist on .NET 10.
- remediation: Replace with <partial name="_ValidationScriptsPartial" /> that holds the jquery.validate and jquery.validate.unobtrusive script tags.

### issue-77 (high, package-compatibility): Students/Index model and using bound to PagedList.Mvc

- filePath: ContosoUniversity/Views/Students/Index.cshtml
- lineNumber: 1
- description: @model PagedList.IPagedList and @using PagedList.Mvc come from the net40 PagedList packages, which do not exist for .NET 10.
- remediation: Change line 1 to @model X.PagedList.IPagedList<ContosoUniversity.Models.Student> and line 2 to @using X.PagedList.Mvc.Core and change the stylesheet link on line 3 to the wwwroot copy of PagedList.css.

### issue-78 (high, package-compatibility): Html.PagedListPager on Students/Index

- filePath: ContosoUniversity/Views/Students/Index.cshtml
- lineNumber: 62
- description: Html.PagedListPager is a System.Web.Mvc HtmlHelper extension from PagedList.Mvc and does not exist for ASP.NET Core.
- remediation: Keep the call with X.PagedList.Mvc.Core (IHtmlHelper.PagedListPager) and keep the Url.Action lambda that passes sortOrder and currentFilter so the paging URLs stay the same.

### issue-79 (medium, mvc-migration): AssemblyInfo.cs duplicates SDK-generated assembly attributes

- filePath: ContosoUniversity/Properties/AssemblyInfo.cs
- lineNumber: 0
- description: In an SDK-style project Properties/AssemblyInfo.cs duplicates the attributes the SDK generates, which fails the build with CS0579 duplicate attribute.
- remediation: Delete AssemblyInfo.cs and move the version values into the project file properties Version, Company and Copyright or set <GenerateAssemblyInfo>false</GenerateAssemblyInfo>.

## Dependencies

- Incompatible: none listed
- Upgradeable: Newtonsoft.Json 6.0.4; EntityFramework 6.1.3
- Build-tool analysis: non-SDK MSBuild project (ToolsVersion 15, packages.config) converted to an SDK-style Microsoft.NET.Sdk.Web project

## Transformation summary

- updatesCompleted: 17
- updatesFailed: 2
- filesModified: 78
- successRate: 89
- description: Converted the ContosoUniversity ASP.NET MVC 5 (.NET Framework 4.7) project in place to a single SDK-style ASP.NET Core MVC project on net10.0 (Program.cs, appsettings.json, wwwroot, ported controllers and views, EF6 6.5.1 kept with its configuration in code, X.PagedList, Application Insights for ASP.NET Core) and deleted the legacy Global.asax, App_Start, web.config and packages.config files. The solution builds with 0 warnings and 0 errors and the project targets net10.0; there are no tests in the project (0 ran), and the application started without a database and served the pages that need no data, while pages that read data were not run here for the missing SQL Server.

## Changes made

### Rewrite ContosoUniversity.csproj as an SDK-style net10.0 web project

- filePath: ContosoUniversity/ContosoUniversity.csproj (Line 1)
- severity: Critical
- category: mvc-migration
- impact: The project now builds with the .NET 10 SDK as Microsoft.NET.Sdk.Web: legacy imports, ProjectTypeGuids, AspNetCompiler target, System.Web and System.Web.Mvc/Razor/WebPages/Optimization/WebGrease/Antlr/Infrastructure/DotNetCompilerPlatform/Net.Compilers references were removed, and packages.config and AssemblyInfo.cs were deleted.
- issueIds: issue-1, issue-2, issue-3, issue-4, issue-5, issue-6, issue-7, issue-8, issue-9, issue-10, issue-11, issue-12, issue-13, issue-14, issue-15, issue-79

Original:
```
<TargetFrameworkVersion>v4.7</TargetFrameworkVersion> ... <Reference Include="System.Web" />
```
Fixed:
```
<Project Sdk="Microsoft.NET.Sdk.Web">
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
```

### EntityFramework 6.1.3 moved to 6.5.1 as a PackageReference, with System.Data.SqlClient

- filePath: ContosoUniversity/ContosoUniversity.csproj (Line 15)
- severity: High
- category: data-access
- impact: Entity Framework 6 stays (code-first models, SchoolContext and migrations unchanged) on a version that runs on .NET 10, with the ADO.NET SqlClient provider.
- issueIds: issue-16

Original:
```
<package id="EntityFramework" version="6.1.3" targetFramework="net452" />
```
Fixed:
```
<PackageReference Include="EntityFramework" Version="6.5.1" />
<PackageReference Include="System.Data.SqlClient" Version="4.9.0" />
```

### Application Insights Web SDK replaced by Microsoft.ApplicationInsights.AspNetCore

- filePath: ContosoUniversity/Program.cs (Line 13)
- severity: High
- category: package-compatibility
- impact: The System.Web HTTP module, ApplicationInsights.config and the Agent.Intercept package are gone; telemetry is enabled through the ASP.NET Core SDK and reads ApplicationInsights:ConnectionString from appsettings.json (left empty, as the old config held no instrumentation key).
- issueIds: issue-17, issue-18, issue-61, issue-62, issue-66

Original:
```
<add name="ApplicationInsightsWebTracking" type="Microsoft.ApplicationInsights.Web.ApplicationInsightsHttpModule, Microsoft.AI.Web" />
```
Fixed:
```
builder.Services.AddApplicationInsightsTelemetry();
```

### PagedList and PagedList.Mvc replaced by X.PagedList and X.PagedList.Mvc.Core

- filePath: ContosoUniversity/Controllers/StudentsController.cs (Line 11)
- severity: High
- category: package-compatibility
- impact: Paging keeps the same ToPagedList(pageNumber, pageSize) call with page size 3 and the same pager markup and URLs (sortOrder, currentFilter, page).
- issueIds: issue-19, issue-20, issue-56, issue-77, issue-78

Original:
```
using PagedList;
@model PagedList.IPagedList<ContosoUniversity.Models.Student>
@using PagedList.Mvc;
```
Fixed:
```
using X.PagedList;
using X.PagedList.Extensions;
@model X.PagedList.IPagedList<ContosoUniversity.Models.Student>
@using X.PagedList.Mvc.Core;
```

### Global.asax, App_Start and HandleError replaced by Program.cs

- filePath: ContosoUniversity/Program.cs (Line 1)
- severity: Critical
- category: mvc-migration
- impact: Application start-up now runs from Program.cs: AddControllersWithViews, UseExceptionHandler("/Home/Error") (with an Error action on HomeController), UseStaticFiles, UseRouting and the same default route, so URLs such as /Students, /Course and /Instructor are unchanged. Global.asax, Global.asax.cs, RouteConfig.cs, FilterConfig.cs and BundleConfig.cs were deleted.
- issueIds: issue-21, issue-22, issue-23, issue-24, issue-25, issue-26, issue-29, issue-30, issue-31

Original:
```
public class MvcApplication : System.Web.HttpApplication { protected void Application_Start() { AreaRegistration.RegisterAllAreas(); ... } }
```
Fixed:
```
app.UseExceptionHandler("/Home/Error");
app.UseStaticFiles();
app.UseRouting();
app.MapControllerRoute(
    name: "Default",
    pattern: "{controller=Home}/{action=Index}/{id?}");
```

### EF6 interceptors registered in the SchoolConfiguration DbConfiguration

- filePath: ContosoUniversity/DAL/SchoolConfiguration.cs (Line 17)
- severity: Medium
- category: data-access
- impact: The two DbCommand interceptors (transient-error test interceptor and SQL logging) are registered when EF6 loads its configuration instead of in Application_Start, which no longer runs; SchoolContext selects the configuration with [DbConfigurationType].
- issueIds: issue-27, issue-28

Original:
```
DbInterception.Add(new SchoolInterceptorTransientErrors());
DbInterception.Add(new SchoolInterceptorLogging());
```
Fixed:
```
AddInterceptor(new SchoolInterceptorTransientErrors());
AddInterceptor(new SchoolInterceptorLogging());
```

### Bundles replaced by plain link and script tags on files under wwwroot

- filePath: ContosoUniversity/Views/Shared/_Layout.cshtml (Line 7)
- severity: High
- category: static-files
- impact: Content, Scripts, fonts and favicon.ico moved to wwwroot with the same names and folder layout (bootstrap.css url(../fonts/...) still resolves); the layout links bootstrap.css then Site.css, modernizr in the head, and jquery, bootstrap, respond at the end, in the old bundle order. The old Departments menu link, which targets a controller that does not exist, is a plain href to /Department so it still answers 404 as before.
- issueIds: issue-32, issue-33, issue-34, issue-35, issue-36, issue-67, issue-68, issue-69, issue-70

Original:
```
@Styles.Render("~/Content/css")
@Scripts.Render("~/bundles/modernizr")
```
Fixed:
```
<link rel="stylesheet" href="~/Content/bootstrap.css" />
<link rel="stylesheet" href="~/Content/Site.css" />
<script src="~/Scripts/modernizr-2.6.2.js"></script>
```

### Validation script bundle replaced by _ValidationScriptsPartial

- filePath: ContosoUniversity/Views/Students/Edit.cshtml (Line 57)
- severity: High
- category: static-files
- impact: The six Create/Edit views load jquery.validate then jquery.validate.unobtrusive from a shared partial, so client-side validation keeps working.
- issueIds: issue-71, issue-72, issue-73, issue-74, issue-75, issue-76

Original:
```
@Scripts.Render("~/bundles/jqueryval")
```
Fixed:
```
<partial name="_ValidationScriptsPartial" />
```

### Controllers ported from System.Web.Mvc to Microsoft.AspNetCore.Mvc

- filePath: ContosoUniversity/Controllers/CourseController.cs (Line 9)
- severity: Critical
- category: mvc-migration
- impact: Course, Home, Instructor and Students controllers derive from the ASP.NET Core Controller and return IActionResult; action names and routes are unchanged. SchoolContext is registered with AddScoped and injected instead of being created with new and disposed by hand.
- issueIds: issue-37, issue-38, issue-39, issue-40

Original:
```
using System.Web.Mvc;
private SchoolContext db = new SchoolContext();
public ActionResult Index()
```
Fixed:
```
using Microsoft.AspNetCore.Mvc;
public CourseController(SchoolContext context) { db = context; }
public IActionResult Index()
```

### HttpStatusCodeResult and HttpNotFound replaced by BadRequest and NotFound

- filePath: ContosoUniversity/Controllers/CourseController.cs (Line 30)
- severity: High
- category: mvc-migration
- impact: The same 400 and 404 status codes are returned from the Details, Edit and Delete actions of the four controllers.
- issueIds: issue-41, issue-42, issue-43, issue-44, issue-45, issue-46, issue-47, issue-48, issue-49

Original:
```
return new HttpStatusCodeResult(HttpStatusCode.BadRequest);
return HttpNotFound();
```
Fixed:
```
return BadRequest();
return NotFound();
```

### Bind(Include = ...) replaced by the positional Bind attribute

- filePath: ContosoUniversity/Controllers/CourseController.cs (Line 56)
- severity: High
- category: mvc-migration
- impact: The same field lists are bound, so posted form field names and overposting protection are unchanged.
- issueIds: issue-50, issue-51, issue-52, issue-53, issue-54

Original:
```
[Bind(Include = "CourseID,Title,Credits,DepartmentID")]
```
Fixed:
```
[Bind("CourseID,Title,Credits,DepartmentID")]
```

### TryUpdateModel replaced by TryUpdateModelAsync with the same whitelist

- filePath: ContosoUniversity/Controllers/StudentsController.cs (Line 147)
- severity: High
- category: mvc-migration
- impact: StudentsController.EditPost is async and updates only LastName, FirstMidName and EnrollmentDate, as before.
- issueIds: issue-55

Original:
```
if (TryUpdateModel(studentToUpdate, "", new string[] { "LastName", "FirstMidName", "EnrollmentDate" }))
```
Fixed:
```
if (await TryUpdateModelAsync(studentToUpdate, "",
   s => s.LastName, s => s.FirstMidName, s => s.EnrollmentDate))
```

### Unused using System.Web removed

- filePath: ContosoUniversity/DAL/SchoolInitializer.cs (Line 4)
- severity: Medium
- category: system-web
- impact: SchoolInitializer and InstructorIndexData compile on .NET 10.
- issueIds: issue-57, issue-58

Original:
```
using System.Web;
```
Fixed:
```
(line removed)
```

### Transient-error test interceptor adjusted to the SqlError constructor of System.Data.SqlClient 4.9

- filePath: ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs (Line 46)
- severity: Low
- category: data-access
- impact: The reflection lookup of SqlError's non-public 7-parameter constructor would throw on .NET 10 (the SqlError type there has constructors with 8 and 9 parameters, checked by reflection), so the %Throw% demo search would have failed; it now uses the 8-parameter constructor.
- issueIds: issue-59

Original:
```
.Where(c => c.GetParameters().Count() == 7).Single();
```
Fixed:
```
.Where(c => c.GetParameters().Count() == 8 && c.GetParameters()[7].ParameterType == typeof(Exception)).Single();
```

### web.config EF6 settings moved to appsettings.json and code

- filePath: ContosoUniversity/appsettings.json (Line 2)
- severity: High
- category: configuration
- impact: The LocalDB default connection (database ContosoUniversity.DAL.SchoolContext) that the entityFramework defaultConnectionFactory supplied is now ConnectionStrings:SchoolContext, read in Program.cs; SchoolConfiguration sets the SqlClient provider services, default connection factory and execution strategy in code. No schema or database change.
- issueIds: issue-60

Original:
```
<defaultConnectionFactory type="System.Data.Entity.Infrastructure.LocalDbConnectionFactory, EntityFramework"><parameters><parameter value="mssqllocaldb" /></parameters>
```
Fixed:
```
"ConnectionStrings": {
```

### Views/Web.config replaced by _ViewImports.cshtml

- filePath: ContosoUniversity/Views/_ViewImports.cshtml (Line 1)
- severity: High
- category: mvc-migration
- impact: Namespaces and tag helpers are imported for all views; Views/Web.config was deleted.
- issueIds: issue-63

Original:
```
<pages pageBaseType="System.Web.Mvc.WebViewPage"> <add namespace="System.Web.Mvc" />
```
Fixed:
```
@using ContosoUniversity
@using ContosoUniversity.Models
@addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers
```

### Web.Debug.config and Web.Release.config transforms deleted

- filePath: ContosoUniversity/Web.Release.config (Line 16)
- severity: Low
- category: configuration
- impact: The XDT transforms are inert on ASP.NET Core and held no settings; no appsettings.Production.json or appsettings.Development.json is needed.
- issueIds: issue-64, issue-65

Original:
```
<compilation xdt:Transform="RemoveAttributes(debug)" />
```
Fixed:
```
(file deleted)
```

## Changes not made

### Not needed: Newtonsoft.Json PackageReference not added

- filePath: ContosoUniversity/ContosoUniversity.csproj (Line 15)
- severity: Low
- category: package-compatibility
- failureReason: Not needed: no .cs or .cshtml file uses Newtonsoft.Json (searched the code), so a PackageReference would add a library the application does not use. The rest of issue-6 (packages.config to PackageReference, client libraries into wwwroot) is done.
- suggestedApproach: Add <PackageReference Include="Newtonsoft.Json" Version="13.0.3" /> if code that needs it is added later.
- issueIds: issue-6

### Started with no database: ContosoUniversity.dll answered its pages; pages that read data need SQL Server

- filePath: ContosoUniversity/Program.cs (Line 1)
- severity: Medium
- category: runtime-verification
- failureReason: The project has no test project, so 0 tests ran, passed or failed. The application was started from a throwaway copy with the connection string reduced to 'Initial Catalog=StartCheck' (no server) and the last log ended 'start check: running'. GET /, /Home/Index, /Home/Contact, /Students/Create and /Instructor/Create answered 200 with the layout (stylesheet, script and menu markup present, and form-control on the Students/Create inputs), /Department answered 404 as in the old application, and Content/Site.css, Scripts/jquery-1.10.2.js, favicon.ico and the glyphicons font answered 200. /Home/About, /Students, /Course, /Course/Create and /Instructor answered 500 only because no database was reachable (InvalidOperationException: This operation requires a connection to the 'master' database ... SqlException: A network-related or instance-specific error occurred while establishing a connection to SQL Server). Not run here: any page that reads or writes data (lists, paging, create, edit, delete), the EF6 migrations and the %Throw% transient-error demo. The app ran on the installed .NET 10 SDK runtime.
- suggestedApproach: Run the application against the SQL Server (LocalDB or full) that holds the ContosoUniversity.DAL.SchoolContext database, set ConnectionStrings:SchoolContext, and click through Students, Course and Instructor.
- issueIds: none

## Files changed

Modified:
- ContosoUniversity/ContosoUniversity.csproj
- ContosoUniversity/Controllers/CourseController.cs
- ContosoUniversity/Controllers/HomeController.cs
- ContosoUniversity/Controllers/InstructorController.cs
- ContosoUniversity/Controllers/StudentsController.cs
- ContosoUniversity/DAL/SchoolContext.cs
- ContosoUniversity/DAL/SchoolConfiguration.cs
- ContosoUniversity/DAL/SchoolInitializer.cs
- ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs
- ContosoUniversity/ViewModels/InstructorIndexData.cs
- ContosoUniversity/Views/Shared/_Layout.cshtml
- ContosoUniversity/Views/Students/Index.cshtml
- ContosoUniversity/Views/Students/Create.cshtml
- ContosoUniversity/Views/Students/Edit.cshtml
- ContosoUniversity/Views/Course/Create.cshtml
- ContosoUniversity/Views/Course/Edit.cshtml
- ContosoUniversity/Views/Instructor/Create.cshtml
- ContosoUniversity/Views/Instructor/Edit.cshtml

Added (moved static files go to wwwroot):
- ContosoUniversity/Program.cs
- ContosoUniversity/Properties/launchSettings.json
- ContosoUniversity/Views/Shared/_ValidationScriptsPartial.cshtml
- ContosoUniversity/Views/_ViewImports.cshtml
- ContosoUniversity/appsettings.json
- ContosoUniversity/wwwroot/Content/PagedList.css
- ContosoUniversity/wwwroot/Content/Site.css
- ContosoUniversity/wwwroot/Content/bootstrap.css
- ContosoUniversity/wwwroot/Content/bootstrap.min.css
- ContosoUniversity/wwwroot/Scripts/bootstrap.js
- ContosoUniversity/wwwroot/Scripts/bootstrap.min.js
- ContosoUniversity/wwwroot/Scripts/jquery-1.10.2.js
- ContosoUniversity/wwwroot/Scripts/jquery-1.10.2.min.js
- ContosoUniversity/wwwroot/Scripts/jquery-1.10.2.min.map
- ContosoUniversity/wwwroot/Scripts/jquery.validate.js
- ContosoUniversity/wwwroot/Scripts/jquery.validate.min.js
- ContosoUniversity/wwwroot/Scripts/jquery.validate.unobtrusive.js
- ContosoUniversity/wwwroot/Scripts/jquery.validate.unobtrusive.min.js
- ContosoUniversity/wwwroot/Scripts/modernizr-2.6.2.js
- ContosoUniversity/wwwroot/Scripts/respond.js
- ContosoUniversity/wwwroot/Scripts/respond.min.js
- ContosoUniversity/wwwroot/favicon.ico
- ContosoUniversity/wwwroot/fonts/glyphicons-halflings-regular.eot
- ContosoUniversity/wwwroot/fonts/glyphicons-halflings-regular.svg
- ContosoUniversity/wwwroot/fonts/glyphicons-halflings-regular.ttf
- ContosoUniversity/wwwroot/fonts/glyphicons-halflings-regular.woff
- M-UPGRADE.md

Deleted (replaced; static files moved to wwwroot):
- ContosoUniversity/App_Start/BundleConfig.cs
- ContosoUniversity/App_Start/FilterConfig.cs
- ContosoUniversity/App_Start/RouteConfig.cs
- ContosoUniversity/ApplicationInsights.config
- ContosoUniversity/Content/PagedList.css
- ContosoUniversity/Content/Site.css
- ContosoUniversity/Content/bootstrap.css
- ContosoUniversity/Content/bootstrap.min.css
- ContosoUniversity/Global.asax
- ContosoUniversity/Global.asax.cs
- ContosoUniversity/Properties/AssemblyInfo.cs
- ContosoUniversity/Scripts/bootstrap.js
- ContosoUniversity/Scripts/bootstrap.min.js
- ContosoUniversity/Scripts/jquery-1.10.2.js
- ContosoUniversity/Scripts/jquery-1.10.2.min.js
- ContosoUniversity/Scripts/jquery-1.10.2.min.map
- ContosoUniversity/Scripts/jquery.validate.js
- ContosoUniversity/Scripts/jquery.validate.min.js
- ContosoUniversity/Scripts/jquery.validate.unobtrusive.js
- ContosoUniversity/Scripts/jquery.validate.unobtrusive.min.js
- ContosoUniversity/Scripts/modernizr-2.6.2.js
- ContosoUniversity/Scripts/respond.js
- ContosoUniversity/Scripts/respond.min.js
- ContosoUniversity/Views/Web.config
- ContosoUniversity/Web.Debug.config
- ContosoUniversity/Web.Release.config
- ContosoUniversity/Web.config
- ContosoUniversity/favicon.ico
- ContosoUniversity/fonts/glyphicons-halflings-regular.eot
- ContosoUniversity/fonts/glyphicons-halflings-regular.svg
- ContosoUniversity/fonts/glyphicons-halflings-regular.ttf
- ContosoUniversity/fonts/glyphicons-halflings-regular.woff
- ContosoUniversity/packages.config

## Build, tests and target

- compile_code: `dotnet build ContosoUniversity.sln` compiled with 0 warnings and 0 errors (Razor views included).
- Left out of the compile: nothing.
- Tests: the project has no test project, so 0 tests ran, passed or failed.
- Start check: started from a throwaway copy with no database; ended 'start check: running'; pages that need no data answered 200, data pages answered 500 only for the missing SQL Server.
- Target check: ContosoUniversity/ContosoUniversity.csproj names net10.0 (check_target: none older than .NET 10.0).
- Not compiled or tested here: anything that reads or writes the database (needs SQL Server), EF6 migrations, the %Throw% interceptor demo.

## After the upgrade

- Set ConnectionStrings:SchoolContext in appsettings.json (or an environment variable / user secrets) for the target SQL Server. The default value reproduces the LocalDB database the old EF6 default connection factory used (Initial Catalog=ContosoUniversity.DAL.SchoolContext); LocalDB exists only on Windows. System.Data.SqlClient does not encrypt by default, as before; add Encrypt settings only if your server requires them.
- Entity Framework 6.5.1 stays, with the EF6 migrations, SchoolConfiguration (DbConfiguration) and no schema change. EF6 on .NET reads no web.config, so provider, connection factory, execution strategy and interceptors are set in SchoolConfiguration.
- Replaced APIs: System.Web.Mvc -> Microsoft.AspNetCore.Mvc, Global.asax/App_Start -> Program.cs, HandleErrorAttribute -> UseExceptionHandler("/Home/Error") with a new HomeController.Error action, System.Web.Optimization bundles -> plain tags on wwwroot files, TryUpdateModel -> TryUpdateModelAsync, HttpStatusCodeResult/HttpNotFound -> BadRequest/NotFound, PagedList(.Mvc) -> X.PagedList(.Mvc.Core), Application Insights Web -> Microsoft.ApplicationInsights.AspNetCore.
- Application Insights is enabled but ApplicationInsights:ConnectionString is empty (the old config held no key); set it to send telemetry.
- Nullable and ImplicitUsings are deliberately off so model binding and validation behave as in the old application.
- The analysis recommendation to add tests was not carried out: the project has no test project. Add characterisation tests for the status codes and the Students paging query when a test database is available.
- Scripts/jquery-1.10.2.intellisense.js and Scripts/jquery.validate-vsdoc.js are design-time files and stay outside wwwroot, so they are not served.
- Verify the Departments menu link: it points at /Department, a controller that never existed, and still returns 404 as in the old application.
