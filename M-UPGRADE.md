# M-UPGRADE: Retest dotnet mssql upgrade

## Job
- Application: Retest dotnet mssql upgrade
- Component: Comp check dotnet mssql
- Stack: ASP.NET MVC (built with MSBuild)
- Current version: ASP.NET MVC 5.2.3 on .NET Framework 4.7
- Target version: ASP.NET Core MVC on .NET 10.0

## Analysis summary
- totalIssues: 60
- criticalIssues: 10
- highIssues: 40
- mediumIssues: 7
- lowIssues: 3
- estimatedEffort: 40-60 hours
- migrationComplexity: Medium
- deprecatedApisFound: 40
- breakingChanges: 57
- compatibilityScore: 25

## Analysis issues

- **issue-1** [critical] (mvc-migration) Non-SDK web application project on .NET Framework 4.7 - `ContosoUniversity/ContosoUniversity.csproj` line 13. The old-style ContosoUniversity.csproj (ProjectTypeGuids web application, TargetFrameworkVersion v4.7, OutputType Library, Microsoft.WebApplication.targets, System.Web references, HintPath references into ..\packages) does not build with dotnet build for net10.0. Remediation: Replace the file with an SDK-style Microsoft.NET.Sdk.Web project with TargetFramework net10.0 and remove ProjectTypeGuids, TargetFrameworkVersion, the Microsoft.WebApplication.targets imports, the EnsureNuGetPackageBuildImports target, the MvcBuildViews target, every System.Web*/HintPath Reference (lines 67-113 and 133-150) and the per-file Compile/Content lists and add PackageReference items for EntityFramework 6.5.x, X.PagedList.Mvc.Core (or PagedList.Core), Microsoft.ApplicationInsights.AspNetCore and System.Data.SqlClient and keep the Migrations/*.resx files as EmbeddedResource next to their .cs files so EF6 migrations still find their resources and keep ContosoUniversity.sln listing the one project (update the project type GUID to the SDK project GUID). No database change is needed.
- **issue-2** [critical] (package-compatibility) Microsoft.AspNet.Mvc 5.2.3 has no .NET 10 build - `ContosoUniversity/packages.config` line 15. Microsoft.AspNet.Mvc 5.2.3 (System.Web.Mvc) is a net45 package and does not restore or run on net10.0. Remediation: Delete the package entry and its System.Web.Mvc HintPath reference (csproj line 94) and use the Microsoft.AspNetCore.Mvc shared framework of Microsoft.NET.Sdk.Web and move the controllers and views to the ASP.NET Core namespaces.
- **issue-3** [critical] (package-compatibility) Microsoft.AspNet.Razor 3.2.3 has no .NET 10 build - `ContosoUniversity/packages.config` line 16. Microsoft.AspNet.Razor (System.Web.Razor) is net45 only and does not restore for net10.0. Remediation: Delete the package entry and the System.Web.Razor HintPath reference (csproj line 101) and use the Razor engine of the ASP.NET Core SDK.
- **issue-4** [critical] (package-compatibility) Microsoft.AspNet.WebPages 3.2.3 has no .NET 10 build - `ContosoUniversity/packages.config` line 18. Microsoft.AspNet.WebPages (System.Web.WebPages, System.Web.Helpers, WebPages.Razor, WebPages.Deployment) is net45 only and does not restore for net10.0. Remediation: Delete the package entry and the System.Web.Helpers, System.Web.WebPages, System.Web.WebPages.Deployment and System.Web.WebPages.Razor references (csproj lines 90, 105, 109, 113).
- **issue-5** [critical] (package-compatibility) Microsoft.Web.Infrastructure has no .NET 10 build - `ContosoUniversity/packages.config` line 22. Microsoft.Web.Infrastructure 1.0.0.0 is net40 only and depends on System.Web, so it does not restore for net10.0. Remediation: Delete the package entry and its HintPath reference in the csproj (line 85-88).
- **issue-6** [critical] (package-compatibility) WebGrease 1.5.2 has no .NET 10 build - `ContosoUniversity/packages.config` line 28. WebGrease (the minifier behind System.Web.Optimization) is .NET Framework only and does not restore for net10.0. Remediation: Delete the package entry and its HintPath reference (csproj WebGrease Reference) and the WebGrease binding redirect in Web.config lines 35-38.
- **issue-7** [critical] (package-compatibility) Antlr 3.4.1.9004 has no .NET 10 build - `ContosoUniversity/packages.config` line 3. Antlr3.Runtime 3.4.1.9004 (a WebGrease dependency) is .NET Framework only and does not restore for net10.0. Remediation: Delete the package entry and the Antlr3.Runtime HintPath reference in the csproj.
- **issue-8** [critical] (package-compatibility) Microsoft.AspNet.Web.Optimization 1.1.3 has no .NET 10 build - `ContosoUniversity/packages.config` line 17. System.Web.Optimization depends on System.Web and does not restore or run on net10.0. Remediation: Delete the package entry and the System.Web.Optimization reference (csproj line 98) and the binding redirect in Web.config lines 31-34 and replace BundleConfig with plain script and link tags to files under wwwroot.
- **issue-9** [critical] (system-web) Global.asax.cs: MvcApplication derives from System.Web.HttpApplication - `ContosoUniversity/Global.asax.cs` line 9. MvcApplication : System.Web.HttpApplication with Application_Start does not exist on ASP.NET Core, so startup never runs and the file does not compile. Remediation: Delete Global.asax.cs and create Program.cs with WebApplication.CreateBuilder, AddControllersWithViews, UseStaticFiles, UseRouting and MapControllerRoute (name Default, pattern {controller=Home}/{action=Index}/{id?}) and move the Application_Start body into it (routes from RouteConfig, the global exception handler from FilterConfig, the EF interceptors from lines 16-17) and drop AreaRegistration.RegisterAllAreas, GlobalFilters and RouteTable usage (lines 3-5, 12-15).
- **issue-10** [critical] (system-web) Global.asax application file - `ContosoUniversity/Global.asax` line 5. The <%@ Application %> directive file is served only by ASP.NET on IIS and is ignored by ASP.NET Core. Remediation: Delete Global.asax and take its startup work into Program.cs and remove its Content entry from the project file.
- **issue-11** [high] (package-compatibility) EntityFramework 6.1.3 must move to 6.5.x - `ContosoUniversity/packages.config` line 5. EntityFramework 6.1.3 has only a net45 build and its HintPath assemblies (EntityFramework.dll, EntityFramework.SqlServer.dll) do not run on .NET 10; EF 6.5.x is the line that runs on modern .NET. Remediation: Add PackageReference EntityFramework 6.5.1 or later in 6.5.x and delete the EntityFramework and EntityFramework.SqlServer HintPath references (csproj lines 49-54) and keep the code-first model, SchoolContext, SchoolConfiguration and the Migrations folder as they are (EF6 stays, no port to EF Core). No database change is needed.
- **issue-12** [high] (package-compatibility) Microsoft.CodeDom.Providers.DotNetCompilerPlatform is a build-only package for the old compiler - `ContosoUniversity/packages.config` line 19. The package and its props import exist only for runtime Razor compilation in ASP.NET and have no .NET 10 build. Remediation: Delete the package entry and the props Import at csproj line 3 and the Reference at csproj line 58 and the EnsureNuGetPackageBuildImports check at csproj line 331.
- **issue-13** [high] (package-compatibility) Microsoft.Net.Compilers 1.3.2 replaces the SDK compiler - `ContosoUniversity/packages.config` line 21. The Roslyn 1.3.2 compiler package (C# 6) imported by csproj line 4 would override the .NET 10 SDK compiler and the project fails to build modern code. Remediation: Delete the package entry and the Import at csproj line 4 and the Error check at csproj line 330.
- **issue-14** [high] (package-compatibility) PagedList.Mvc 4.5.0.0 depends on System.Web.Mvc - `ContosoUniversity/packages.config` line 26. PagedList.Mvc (the PagedListPager helper) is built against System.Web.Mvc and does not run on ASP.NET Core. Remediation: Delete the package entry and csproj reference (PagedList.Mvc HintPath) and add the X.PagedList.Mvc.Core package (successor of PagedList.Mvc with the same Html.PagedListPager helper) and change the view and controller usings from PagedList to X.PagedList.
- **issue-15** [medium] (package-compatibility) PagedList 1.17.0.0 has no .NET 10 build - `ContosoUniversity/packages.config` line 25. PagedList 1.17.0.0 ships only net40 and portable builds, so it restores only through the .NET Framework fallback (NU1701) and is not compatible. Remediation: Delete the package entry and the PagedList HintPath reference and add the X.PagedList package (netstandard build of the same IPagedList/ToPagedList API) and change usings in StudentsController.cs and Views/Students/Index.cshtml to X.PagedList.
- **issue-16** [high] (package-compatibility) Microsoft.ApplicationInsights.Agent.Intercept 2.0.6 has no .NET 10 build - `ContosoUniversity/packages.config` line 9. The agent intercept package is .NET Framework only and does not restore for net10.0. Remediation: Delete the package entry and its csproj HintPath (line 133) and add Microsoft.ApplicationInsights.AspNetCore and call builder.Services.AddApplicationInsightsTelemetry() in Program.cs.
- **issue-17** [high] (package-compatibility) Microsoft.ApplicationInsights.DependencyCollector 2.2.0 has no .NET 10 build - `ContosoUniversity/packages.config` line 10. The .NET Framework dependency collector (net45) does not restore for net10.0. Remediation: Delete the package entry and its csproj HintPath (line 136) and rely on Microsoft.ApplicationInsights.AspNetCore, which includes dependency collection.
- **issue-18** [high] (package-compatibility) Microsoft.ApplicationInsights.PerfCounterCollector 2.2.0 has no .NET 10 build - `ContosoUniversity/packages.config` line 11. The Windows performance counter collector (net45) does not restore for net10.0. Remediation: Delete the package entry and its csproj HintPath (line 139) and rely on Microsoft.ApplicationInsights.AspNetCore.
- **issue-19** [high] (package-compatibility) Microsoft.ApplicationInsights.Web 2.2.0 depends on System.Web - `ContosoUniversity/packages.config` line 12. The Web telemetry package (ApplicationInsightsHttpModule, System.Web initializers) is net45 only and does not run on ASP.NET Core. Remediation: Delete the package entry and its csproj HintPath (line 148) and add Microsoft.ApplicationInsights.AspNetCore and call AddApplicationInsightsTelemetry() in Program.cs.
- **issue-20** [high] (package-compatibility) Microsoft.ApplicationInsights.WindowsServer 2.2.0 has no .NET 10 build - `ContosoUniversity/packages.config` line 13. The WindowsServer package (net45) does not restore for net10.0. Remediation: Delete the package entry and its csproj HintPath (line 145) and rely on Microsoft.ApplicationInsights.AspNetCore.
- **issue-21** [high] (package-compatibility) Microsoft.ApplicationInsights.WindowsServer.TelemetryChannel 2.2.0 has no .NET 10 build - `ContosoUniversity/packages.config` line 14. The server telemetry channel (net45) does not restore for net10.0. Remediation: Delete the package entry and its csproj HintPath (line 142) and rely on Microsoft.ApplicationInsights.AspNetCore.
- **issue-22** [high] (configuration) ApplicationInsights.config is not read on ASP.NET Core - `ContosoUniversity/ApplicationInsights.config` line 0. ApplicationInsights.config lists System.Web based initializers and modules (Microsoft.AI.Web, Microsoft.AI.WindowsServer) that ASP.NET Core does not load. Remediation: Delete ApplicationInsights.config and its Content entry (csproj) and configure telemetry with AddApplicationInsightsTelemetry() and the connection string in appsettings.json (ApplicationInsights:ConnectionString) and take the instrumentation key from the file's InstrumentationKey element if one is set.
- **issue-23** [high] (system-web) web.config httpModules registers a System.Web HTTP module - `ContosoUniversity/Web.config` line 22. <httpModules> registers ApplicationInsightsHttpModule, which ASP.NET Core never loads. Remediation: Remove the <httpModules> element and replace the module with AddApplicationInsightsTelemetry() in Program.cs.
- **issue-24** [high] (system-web) web.config system.webServer modules registers a managed module - `ContosoUniversity/Web.config` line 57. <system.webServer><modules> adds ApplicationInsightsHttpModule, whose assembly is not part of the target. Remediation: Remove the <modules> block and the validation element at line 54 and let the publish step generate the ASP.NET Core Module web.config.
- **issue-25** [high] (mvc-migration) Views/Web.config Razor configuration - `ContosoUniversity/Views/Web.config` line 12. Views/Web.config configures system.web.webPages.razor (MvcWebRazorHostFactory, WebViewPage, namespaces System.Web.Mvc, System.Web.Optimization, System.Web.Routing) and the BlockViewHandler (System.Web.HttpNotFoundHandler); ASP.NET Core reads none of it, so view namespaces are missing. Remediation: Delete Views/Web.config and add Views/_ViewImports.cshtml with @using ContosoUniversity, @using ContosoUniversity.Models, @using ContosoUniversity.ViewModels and @addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers (views are not served directly in ASP.NET Core, so the block handler is not needed).
- **issue-26** [high] (mvc-migration) RouteConfig uses System.Web.Routing - `ContosoUniversity/App_Start/RouteConfig.cs` line 16. RouteCollection, IgnoreRoute, MapRoute and UrlParameter.Optional do not exist in ASP.NET Core. Remediation: Delete RouteConfig.cs and in Program.cs call app.MapControllerRoute(name: "Default", pattern: "{controller=Home}/{action=Index}/{id?}") keeping the same URLs and drop the {resource}.axd IgnoreRoute (line 14).
- **issue-27** [high] (mvc-migration) FilterConfig registers System.Web.Mvc HandleErrorAttribute - `ContosoUniversity/App_Start/FilterConfig.cs` line 10. GlobalFilterCollection and HandleErrorAttribute do not exist in ASP.NET Core, and the Error view is shown only through that filter. Remediation: Delete FilterConfig.cs and add app.UseExceptionHandler("/Home/Error") in Program.cs (outside Development) and an Error action in HomeController that returns View() so Views/Shared/Error.cshtml is still shown.
- **issue-28** [high] (system-web) BundleConfig uses System.Web.Optimization - `ContosoUniversity/App_Start/BundleConfig.cs` line 11. ScriptBundle, StyleBundle and BundleCollection do not exist on the target. Remediation: Delete BundleConfig.cs and write the bundle files as plain script and link tags in _Layout.cshtml and the form views (jquery-1.10.2.js; jquery.validate.js and jquery.validate.unobtrusive.js; modernizr-2.6.2.js; bootstrap.js and respond.js; bootstrap.css and Site.css) all served from wwwroot.
- **issue-29** [high] (mvc-migration) CourseController uses System.Web.Mvc - `ContosoUniversity/Controllers/CourseController.cs` line 8. Controller, ActionResult, SelectList and the attributes come from System.Web.Mvc, which is not on the target. Remediation: Replace using System.Web and System.Web.Mvc with Microsoft.AspNetCore.Mvc and Microsoft.AspNetCore.Mvc.Rendering and return IActionResult and keep ValidateAntiForgeryToken, HttpPost, ActionName and the action names, routes and form fields unchanged and register SchoolContext through the existing parameterless construction or AddScoped.
- **issue-30** [high] (mvc-migration) HomeController uses System.Web.Mvc - `ContosoUniversity/Controllers/HomeController.cs` line 7. Controller and ActionResult come from System.Web.Mvc, which is not on the target. Remediation: Replace using System.Web and System.Web.Mvc with Microsoft.AspNetCore.Mvc and return IActionResult and add an Error action for the exception handler.
- **issue-31** [high] (mvc-migration) InstructorController uses System.Web.Mvc - `ContosoUniversity/Controllers/InstructorController.cs` line 8. Controller, ActionResult and SelectList come from System.Web.Mvc, which is not on the target. Remediation: Replace using System.Web and System.Web.Mvc with Microsoft.AspNetCore.Mvc and Microsoft.AspNetCore.Mvc.Rendering and return IActionResult and keep the EF6 Include and explicit Load calls as they are.
- **issue-32** [high] (mvc-migration) StudentsController uses System.Web.Mvc - `ContosoUniversity/Controllers/StudentsController.cs` line 8. Controller and ActionResult come from System.Web.Mvc, which is not on the target. Remediation: Replace using System.Web and System.Web.Mvc with Microsoft.AspNetCore.Mvc and return IActionResult.
- **issue-33** [high] (mvc-migration) CourseController returns HttpStatusCodeResult and HttpNotFound - `ContosoUniversity/Controllers/CourseController.cs` line 30. HttpStatusCodeResult and HttpNotFound() do not exist in ASP.NET Core (lines 30, 70, 103 and 35, 75, 108). Remediation: Replace new HttpStatusCodeResult(HttpStatusCode.BadRequest) with BadRequest() or StatusCode(400) at lines 30, 70, 103 and HttpNotFound() with NotFound() at lines 35, 75, 108.
- **issue-34** [high] (mvc-migration) InstructorController returns HttpStatusCodeResult and HttpNotFound - `ContosoUniversity/Controllers/InstructorController.cs` line 60. HttpStatusCodeResult and HttpNotFound() do not exist in ASP.NET Core (lines 60, 100, 133 and 65, 105, 138). Remediation: Replace new HttpStatusCodeResult(HttpStatusCode.BadRequest) with BadRequest() at lines 60, 100, 133 and HttpNotFound() with NotFound() at lines 65, 105, 138.
- **issue-35** [high] (mvc-migration) StudentsController returns HttpStatusCodeResult and HttpNotFound - `ContosoUniversity/Controllers/StudentsController.cs` line 73. HttpStatusCodeResult and HttpNotFound() do not exist in ASP.NET Core (lines 73, 120, 139, 165 and 78, 125, 174). Remediation: Replace new HttpStatusCodeResult(HttpStatusCode.BadRequest) with BadRequest() at lines 73, 120, 139, 165 and HttpNotFound() with NotFound() at lines 78, 125, 174.
- **issue-36** [high] (breaking-change) [Bind(Include = ...)] on CourseController.Create - `ContosoUniversity/Controllers/CourseController.cs` line 52. ASP.NET Core's BindAttribute has no Include property (its constructor takes the property names), so this does not compile. Remediation: Change to [Bind("CourseID", "Title", "Credits", "DepartmentID")] with the same property list.
- **issue-37** [high] (breaking-change) [Bind(Include = ...)] on CourseController.Edit - `ContosoUniversity/Controllers/CourseController.cs` line 86. ASP.NET Core's BindAttribute has no Include property, so this does not compile. Remediation: Change to [Bind("CourseID", "Title", "Credits", "DepartmentID")] with the same property list.
- **issue-38** [high] (breaking-change) [Bind(Include = ...)] on InstructorController.Create - `ContosoUniversity/Controllers/InstructorController.cs` line 82. ASP.NET Core's BindAttribute has no Include property, so this does not compile. Remediation: Change to [Bind("ID", "LastName", "FirstMidName", "HireDate")] with the same property list.
- **issue-39** [high] (breaking-change) [Bind(Include = ...)] on InstructorController.Edit - `ContosoUniversity/Controllers/InstructorController.cs` line 116. ASP.NET Core's BindAttribute has no Include property, so this does not compile. Remediation: Change to [Bind("ID", "LastName", "FirstMidName", "HireDate")] with the same property list.
- **issue-40** [high] (breaking-change) [Bind(Include = ...)] on StudentsController.Create - `ContosoUniversity/Controllers/StudentsController.cs` line 94. ASP.NET Core's BindAttribute has no Include property, so this does not compile. Remediation: Change to [Bind("LastName", "FirstMidName", "EnrollmentDate")] with the same property list.
- **issue-41** [high] (breaking-change) Synchronous TryUpdateModel in StudentsController.EditPost - `ContosoUniversity/Controllers/StudentsController.cs` line 142. The synchronous TryUpdateModel(model, prefix, string[] includeProperties) does not exist in ASP.NET Core, which has only TryUpdateModelAsync. Remediation: Make EditPost async Task<IActionResult> and call await TryUpdateModelAsync(studentToUpdate, "", s => s.LastName, s => s.FirstMidName, s => s.EnrollmentDate) and keep the RetryLimitExceededException handling.
- **issue-42** [high] (system-web) _Layout.cshtml renders System.Web.Optimization bundles - `ContosoUniversity/Views/Shared/_Layout.cshtml` line 7. Styles.Render and Scripts.Render (lines 7, 8, 41, 42) do not exist without System.Web.Optimization. Remediation: Replace line 7 with link tags for ~/Content/bootstrap.css and ~/Content/Site.css and line 8 with a script tag for modernizr-2.6.2.js and line 41 with jquery-1.10.2.js and line 42 with bootstrap.js and respond.js, each through Url.Content and served from wwwroot.
- **issue-43** [high] (system-web) Course/Create.cshtml renders a System.Web.Optimization bundle - `ContosoUniversity/Views/Course/Create.cshtml` line 63. Scripts.Render does not exist without System.Web.Optimization. Remediation: Replace with script tags for jquery.validate.js and jquery.validate.unobtrusive.js (or a shared _ValidationScriptsPartial rendered with partial).
- **issue-44** [high] (system-web) Course/Edit.cshtml renders a System.Web.Optimization bundle - `ContosoUniversity/Views/Course/Edit.cshtml` line 57. Scripts.Render does not exist without System.Web.Optimization. Remediation: Replace with script tags for jquery.validate.js and jquery.validate.unobtrusive.js.
- **issue-45** [high] (system-web) Instructor/Create.cshtml renders a System.Web.Optimization bundle - `ContosoUniversity/Views/Instructor/Create.cshtml` line 55. Scripts.Render does not exist without System.Web.Optimization. Remediation: Replace with script tags for jquery.validate.js and jquery.validate.unobtrusive.js.
- **issue-46** [high] (system-web) Instructor/Edit.cshtml renders a System.Web.Optimization bundle - `ContosoUniversity/Views/Instructor/Edit.cshtml` line 57. Scripts.Render does not exist without System.Web.Optimization. Remediation: Replace with script tags for jquery.validate.js and jquery.validate.unobtrusive.js.
- **issue-47** [high] (system-web) Students/Create.cshtml renders a System.Web.Optimization bundle - `ContosoUniversity/Views/Students/Create.cshtml` line 55. Scripts.Render does not exist without System.Web.Optimization. Remediation: Replace with script tags for jquery.validate.js and jquery.validate.unobtrusive.js.
- **issue-48** [high] (system-web) Students/Edit.cshtml renders a System.Web.Optimization bundle - `ContosoUniversity/Views/Students/Edit.cshtml` line 57. Scripts.Render does not exist without System.Web.Optimization. Remediation: Replace with script tags for jquery.validate.js and jquery.validate.unobtrusive.js.
- **issue-49** [high] (package-compatibility) Students/Index.cshtml uses PagedList.Mvc helper - `ContosoUniversity/Views/Students/Index.cshtml` line 62. @using PagedList.Mvc and Html.PagedListPager come from PagedList.Mvc, which is built on System.Web.Mvc. Remediation: Change line 1 to @model X.PagedList.IPagedList<ContosoUniversity.Models.Student> and line 2 to @using X.PagedList.Mvc.Core and keep the Html.PagedListPager call at line 62 and the PagedList.css link.
- **issue-50** [medium] (package-compatibility) StudentsController uses PagedList ToPagedList - `ContosoUniversity/Controllers/StudentsController.cs` line 65. using PagedList and ToPagedList come from the net40 PagedList package. Remediation: Change using PagedList (line 11) to using X.PagedList and keep ToPagedList(pageNumber, pageSize) so paging behaves the same.
- **issue-51** [high] (configuration) web.config entityFramework section and defaultConnectionFactory - `ContosoUniversity/Web.config` line 66. The <entityFramework> section (LocalDbConnectionFactory with mssqllocaldb, the SqlProviderServices provider) and its configSections entry (line 9) are not read on .NET 10, so the provider and connection factory are lost. Remediation: Remove the <entityFramework> element and its configSections entry and register the SqlServer provider and the connection factory in the existing code-based SchoolConfiguration (SetProviderServices("System.Data.SqlClient", SqlProviderServices.Instance) and SetDefaultConnectionFactory) and put the connection string in appsettings.json ConnectionStrings:SchoolContext. The database is not changed by this.
- **issue-52** [high] (configuration) SchoolContext has no connection string - `ContosoUniversity/DAL/SchoolContext.cs` line 7. SchoolContext() uses the default convention (database named after the class on the LocalDb factory from web.config), and the app has no <connectionStrings>, so on the target it connects to no configured server. Remediation: Add a constructor SchoolContext(string nameOrConnectionString) : base(nameOrConnectionString) and build the context in controllers from a connection string read from appsettings.json (ConnectionStrings:SchoolContext) through IConfiguration and DI (AddScoped) and give the string the same server and database name the app used before, plus TrustServerCertificate=True or Encrypt=False if the server has no trusted certificate.
- **issue-53** [medium] (system-web) EF interceptors registered in Application_Start - `ContosoUniversity/Global.asax.cs` line 16. DbInterception.Add runs in the removed Application_Start, so the logging and transient-error interceptors are never registered. Remediation: Register the interceptors in the SchoolConfiguration constructor with AddInterceptor(new SchoolInterceptorLogging()) (lines 16-17 of Global.asax.cs) or call DbInterception.Add in Program.cs before the first context is used.
- **issue-54** [medium] (deprecated-api) SchoolInterceptorTransientErrors reflects over private SqlClient constructors - `ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs` line 40. CreateDummySqlException looks up non-public constructors of SqlError (7 parameters) and SqlException (4 parameters) with Single(), which throws InvalidOperationException on System.Data.SqlClient for .NET 10 whose internals differ, and the file needs the System.Data.SqlClient package. Remediation: Add the System.Data.SqlClient PackageReference and delete the interceptor, or remove the line 40 and line 46 reflection and throw a different test exception, and remove its registration in Global.asax.cs line 16 (it is a dummy class for generating errors).
- **issue-55** [medium] (mvc-migration) Scripts folder is outside wwwroot - `ContosoUniversity/Scripts/jquery-1.10.2.js` line 0. Scripts/ (jquery-1.10.2, jquery.validate, unobtrusive, modernizr-2.6.2, bootstrap, respond) is not served by ASP.NET Core because only wwwroot is served. Remediation: Move the Scripts folder to wwwroot/Scripts with the same file names and versions and keep the URLs /Scripts/... and enable app.UseStaticFiles() in Program.cs.
- **issue-56** [medium] (mvc-migration) Content, fonts and favicon are outside wwwroot - `ContosoUniversity/Content/bootstrap.css` line 2399. Content/*.css, fonts/glyphicons-* and favicon.ico are not served by ASP.NET Core; bootstrap.css references ../fonts/ so the folder layout must stay. Remediation: Move Content to wwwroot/Content and fonts to wwwroot/fonts and favicon.ico to wwwroot with the same names so the ../fonts paths in bootstrap.css still resolve and enable app.UseStaticFiles() in Program.cs.
- **issue-57** [medium] (configuration) web.config appSettings and system.web are not read - `ContosoUniversity/Web.config` line 12. appSettings (webpages:*, ClientValidationEnabled, UnobtrusiveJavaScriptEnabled) and system.web (compilation, httpRuntime targetFramework) have no effect on ASP.NET Core. Remediation: Delete the webpages:* keys and the system.web compilation and httpRuntime elements and the binding redirects (lines 25-52) and rely on the Core defaults for client validation and unobtrusive attributes and add appsettings.json with the connection string and Application Insights settings.
- **issue-58** [low] (configuration) system.codedom compilers section - `ContosoUniversity/Web.config` line 60. system.codedom registers the DotNetCompilerPlatform providers used for runtime view compilation, which ASP.NET Core does not use. Remediation: Delete the system.codedom section with the file when web.config is removed.
- **issue-59** [low] (configuration) Web.Debug.config transform - `ContosoUniversity/Web.Debug.config` line 25. The XDT transform of web.config (customErrors RemoteOnly) is not applied to appsettings.json. Remediation: Delete Web.Debug.config and carry any value that mattered to appsettings.Development.json and use the exception handler in Program.cs for custom errors.
- **issue-60** [low] (configuration) Web.Release.config transform - `ContosoUniversity/Web.Release.config` line 18. The XDT transform of web.config (compilation debug removal, customErrors RemoteOnly) is not applied to appsettings.json. Remediation: Delete Web.Release.config and carry any value that mattered to appsettings.Production.json.

## Dependencies

Incompatible: none listed in the analysis (the package issues above are the incompatible ones).

Upgradeable:
- Newtonsoft.Json 6.0.4
- Microsoft.ApplicationInsights 2.2.0
- EntityFramework 6.1.3

Build tool analysis: the old project was a non-SDK MSBuild project (ProjectTypeGuids web application, packages.config, HintPath references); it is now an SDK-style Microsoft.NET.Sdk.Web project built with `dotnet build`.

## Transformation summary
- updatesCompleted: 17
- updatesFailed: 1
- filesModified: 82
- successRate: 94
- description: Converted the ContosoUniversity ASP.NET MVC 5 / .NET Framework 4.7 project into one SDK-style ASP.NET Core MVC project on net10.0 (Program.cs, appsettings.json, wwwroot, ASP.NET Core controllers and views, EF6 6.5.1 kept with code-based configuration, X.PagedList, Application Insights for ASP.NET Core) and deleted the legacy Global.asax, Web.config, App_Start and packages.config files. The project builds with dotnet build and targets net10.0; there is no test project, and the app started with no database (data pages answered 500 for the missing LocalDB).

## Changes made

### Convert the project to an SDK-style Microsoft.NET.Sdk.Web project on net10.0
- File: `ContosoUniversity/ContosoUniversity.csproj (Line 1)`
- Severity: Critical; category: mvc-migration
- Impact: The project now builds with dotnet build for net10.0; System.Web, Microsoft.AspNet.*, WebGrease, Antlr, Microsoft.Net.Compilers, DotNetCompilerPlatform and Web.Infrastructure references and packages.config entries are gone; Migrations .resx files stay embedded next to their .cs files.
- Issues: issue-1, issue-2, issue-3, issue-4, issue-5, issue-6, issue-7, issue-8, issue-12, issue-13
- Original: `<TargetFrameworkVersion>v4.7</TargetFrameworkVersion> ... <Reference Include="System.Web.Mvc, Version=5.2.3.0 ...">`
- Fixed: `<Project Sdk="Microsoft.NET.Sdk.Web"> <TargetFramework>net10.0</TargetFramework> ... <EmbeddedResource Update="Migrations\201704072033529_Initial.resx"><DependentUpon>201704072033529_Initial.cs</DependentUpon>`

### Move Entity Framework 6.1.3 to 6.5.1 and add System.Data.SqlClient
- File: `ContosoUniversity/ContosoUniversity.csproj (Line 13)`
- Severity: High; category: package-compatibility
- Impact: EF6 runs on .NET 10; code-first model, SchoolConfiguration and Migrations are unchanged and no database change is made.
- Issues: issue-11
- Original: `<package id="EntityFramework" version="6.1.3" targetFramework="net452" />`
- Fixed: `<PackageReference Include="EntityFramework" Version="6.5.1" /> <PackageReference Include="System.Data.SqlClient" Version="4.9.0" />`

### Replace the Application Insights .NET Framework packages and ApplicationInsights.config
- File: `ContosoUniversity/ContosoUniversity.csproj (Line 17)`
- Severity: High; category: package-compatibility
- Impact: Telemetry now comes from Microsoft.ApplicationInsights.AspNetCore (AddApplicationInsightsTelemetry in Program.cs, ApplicationInsights:ConnectionString in appsettings.json); ApplicationInsights.config and the System.Web HTTP module registrations are removed. The old file set no InstrumentationKey, so the connection string is empty.
- Issues: issue-16, issue-17, issue-18, issue-19, issue-20, issue-21, issue-22, issue-23, issue-24
- Original: `Microsoft.ApplicationInsights.Web 2.2.0, .WindowsServer 2.2.0, .DependencyCollector, .PerfCounterCollector, .Agent.Intercept; ApplicationInsights.config; <httpModules>/<modules> ApplicationInsightsHttpModule`
- Fixed: `<PackageReference Include="Microsoft.ApplicationInsights.AspNetCore" Version="2.23.0" /> builder.Services.AddApplicationInsightsTelemetry();`

### Replace PagedList / PagedList.Mvc with X.PagedList and X.PagedList.Mvc.Core
- File: `ContosoUniversity/Controllers/StudentsController.cs (Line 9)`
- Severity: High; category: package-compatibility
- Impact: Students paging keeps ToPagedList(pageNumber, pageSize), Html.PagedListPager and the same page URLs.
- Issues: issue-14, issue-15, issue-49, issue-50
- Original: `using PagedList; ... @model PagedList.IPagedList<ContosoUniversity.Models.Student> @using PagedList.Mvc;`
- Fixed: `using X.PagedList; using X.PagedList.Extensions; ... @model X.PagedList.IPagedList<ContosoUniversity.Models.Student> @using X.PagedList.Mvc.Core;`

### Replace Global.asax / MvcApplication with Program.cs
- File: `ContosoUniversity/Program.cs (Line 1)`
- Severity: Critical; category: system-web
- Impact: Startup is a WebApplication host with AddControllersWithViews, AddApplicationInsightsTelemetry, a scoped SchoolContext built from ConnectionStrings:SchoolContext, UseStaticFiles, UseRouting; Global.asax and Global.asax.cs are deleted.
- Issues: issue-9, issue-10
- Original: `public class MvcApplication : System.Web.HttpApplication { protected void Application_Start() { ... } }`
- Fixed: `var builder = WebApplication.CreateBuilder(args); builder.Services.AddControllersWithViews(); ... app.Run();`

### Move RouteConfig to MapControllerRoute
- File: `ContosoUniversity/Program.cs (Line 37)`
- Severity: High; category: mvc-migration
- Impact: Same URLs: {controller=Home}/{action=Index}/{id?}; the .axd ignore route is dropped. RouteConfig.cs is deleted.
- Issues: issue-26
- Original: `routes.MapRoute(name: "Default", url: "{controller}/{action}/{id}", defaults: new { controller = "Home", action = "Index", id = UrlParameter.Optional });`
- Fixed: `app.MapControllerRoute(name: "Default", pattern: "{controller=Home}/{action=Index}/{id?}");`

### Replace the HandleError global filter with the exception handler and an Error action
- File: `ContosoUniversity/Program.cs (Line 30)`
- Severity: High; category: mvc-migration
- Impact: Outside Development unhandled exceptions are shown by Views/Shared/Error.cshtml through /Home/Error; FilterConfig.cs is deleted.
- Issues: issue-27
- Original: `filters.Add(new HandleErrorAttribute());`
- Fixed: `app.UseExceptionHandler("/Home/Error"); public IActionResult Error() { return View(); }`

### Replace System.Web.Optimization bundles with static link and script tags
- File: `ContosoUniversity/Views/Shared/_Layout.cshtml (Line 7)`
- Severity: High; category: system-web
- Impact: Layout and the six form views load the same files from wwwroot with plain tags (the jqueryval bundle is the new Views/Shared/_ValidationScriptsPartial.cshtml). Site.css is referenced with its real casing because the old bundle's site.css would 404 on case-sensitive file systems. BundleConfig.cs is deleted.
- Issues: issue-28, issue-42, issue-43, issue-44, issue-45, issue-46, issue-47, issue-48
- Original: `@Styles.Render("~/Content/css") ... @Scripts.Render("~/bundles/jqueryval")`
- Fixed: `<link href="@Url.Content("~/Content/bootstrap.css")" ... /> ... @await Html.PartialAsync("_ValidationScriptsPartial")`

### Replace Views/Web.config with Views/_ViewImports.cshtml
- File: `ContosoUniversity/Views/_ViewImports.cshtml (Line 1)`
- Severity: High; category: mvc-migration
- Impact: Views get the project namespaces and the MVC tag helpers; Views/Web.config (Razor host, BlockViewHandler) is deleted.
- Issues: issue-25
- Original: `<pages pageBaseType="System.Web.Mvc.WebViewPage"> <add namespace="ContosoUniversity" />`
- Fixed: `@using ContosoUniversity @using ContosoUniversity.Models @using ContosoUniversity.ViewModels @addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers`

### Move the four controllers to Microsoft.AspNetCore.Mvc
- File: `ContosoUniversity/Controllers/CourseController.cs (Line 5)`
- Severity: High; category: mvc-migration
- Impact: Controllers return IActionResult with BadRequest()/NotFound(), take SchoolContext by constructor injection (disposed by the container) and keep their action names, routes and form fields. HomeController gains the Error action.
- Issues: issue-29, issue-30, issue-31, issue-32, issue-33, issue-34, issue-35
- Original: `using System.Web.Mvc; private SchoolContext db = new SchoolContext(); return new HttpStatusCodeResult(HttpStatusCode.BadRequest); return HttpNotFound();`
- Fixed: `using Microsoft.AspNetCore.Mvc; public CourseController(SchoolContext context) { db = context; } return BadRequest(); return NotFound();`

### Replace [Bind(Include = ...)] with the Bind constructor
- File: `ContosoUniversity/Controllers/CourseController.cs (Line 52)`
- Severity: High; category: breaking-change
- Impact: Same bound properties on Course, Instructor and Student create/edit actions.
- Issues: issue-36, issue-37, issue-38, issue-39, issue-40
- Original: `[Bind(Include = "CourseID,Title,Credits,DepartmentID")] Course course`
- Fixed: `[Bind("CourseID", "Title", "Credits", "DepartmentID")] Course course`

### Use TryUpdateModelAsync in StudentsController.EditPost
- File: `ContosoUniversity/Controllers/StudentsController.cs (Line 136)`
- Severity: High; category: breaking-change
- Impact: Same updated properties (LastName, FirstMidName, EnrollmentDate) and the same RetryLimitExceededException handling.
- Issues: issue-41
- Original: `public ActionResult EditPost(int? id) ... if (TryUpdateModel(studentToUpdate, "", new string[] { "LastName", "FirstMidName", "EnrollmentDate" }))`
- Fixed: `public async Task<IActionResult> EditPost(int? id) ... if (await TryUpdateModelAsync(studentToUpdate, "", s => s.LastName, s => s.FirstMidName, s => s.EnrollmentDate))`

### Move the EF6 provider, connection factory and interceptors into SchoolConfiguration and give SchoolContext a connection-string constructor
- File: `ContosoUniversity/DAL/SchoolConfiguration.cs (Line 17)`
- Severity: High; category: configuration
- Impact: The <entityFramework> section and the Application_Start DbInterception.Add calls are code-based now; the connection string comes from appsettings.json (ConnectionStrings:SchoolContext, the same LocalDb server and database name the old convention used). Database and schema are not changed.
- Issues: issue-51, issue-52, issue-53
- Original: `<defaultConnectionFactory type="...LocalDbConnectionFactory"> ... DbInterception.Add(new SchoolInterceptorTransientErrors()); public class SchoolContext : DbContext`
- Fixed: `SetProviderServices("System.Data.SqlClient", SqlProviderServices.Instance); SetDefaultConnectionFactory(new LocalDbConnectionFactory("mssqllocaldb")); AddInterceptor(new SchoolInterceptorTransientErrors()); AddInterceptor(new SchoolInterceptorLogging()); public SchoolContext(string nameOrConnectionString) : base(nameOrConnectionString)`

### Fix the SqlError reflection in SchoolInterceptorTransientErrors for System.Data.SqlClient on .NET
- File: `ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs (Line 45)`
- Severity: Medium; category: deprecated-api
- Impact: The interceptor is kept and works: on .NET the private SqlError constructor has 8 parameters (an extra Exception); I ran the reflection in a throwaway console project and it produced a SqlException with Number 20.
- Issues: issue-54
- Original: `GetConstructors(...).Where(c => c.GetParameters().Count() == 7).Single(); Invoke(new object[] { sqlErrorNumber, (byte)0, (byte)0, "", "", "", 1 })`
- Fixed: `GetConstructors(...).Where(c => c.GetParameters().Count() == 8).Single(); Invoke(new object[] { sqlErrorNumber, (byte)0, (byte)0, "", "", "", 1, null })`

### Move Scripts, Content, fonts and favicon.ico under wwwroot
- File: `ContosoUniversity/wwwroot/Content/bootstrap.css (Line 2399)`
- Severity: Medium; category: mvc-migration
- Impact: Same URLs (/Scripts/..., /Content/..., /fonts/..., /favicon.ico) served by UseStaticFiles; the ../fonts/ paths in bootstrap.css still resolve (checked with a start of the app: Site.css, jquery-1.10.2.js, the woff font and favicon answered 200).
- Issues: issue-55, issue-56
- Original: `ContosoUniversity/Scripts, ContosoUniversity/Content, ContosoUniversity/fonts, ContosoUniversity/favicon.ico`
- Fixed: `ContosoUniversity/wwwroot/Scripts, wwwroot/Content, wwwroot/fonts, wwwroot/favicon.ico; app.UseStaticFiles();`

### Replace web.config appSettings/system.web/codedom and the Debug/Release transforms with appsettings.json
- File: `ContosoUniversity/appsettings.json (Line 1)`
- Severity: Medium; category: configuration
- Impact: Connection string, Application Insights and logging settings are in appsettings.json / appsettings.Development.json; the webpages:* keys, compilation, httpRuntime, binding redirects and system.codedom had no effect on ASP.NET Core and the transform files contained only commented-out examples. Web.config, Web.Debug.config and Web.Release.config are deleted.
- Issues: issue-57, issue-58, issue-59, issue-60
- Original: `<appSettings><add key="UnobtrusiveJavaScriptEnabled" value="true" /> ... <system.codedom>`
- Fixed: `{ "ConnectionStrings": { "SchoolContext": "..." }, "ApplicationInsights": { "ConnectionString": "" } }`

### Keep date fields editable in dd-MM-yyyy
- File: `ContosoUniversity/Views/Students/Create.cshtml (Line 37)`
- Severity: Medium; category: mvc-migration
- Impact: ASP.NET Core's EditorFor renders type="date" for DataType.Date, which cannot show the dd-MM-yyyy DisplayFormat value; TextBoxFor with the same format keeps the old text input and value format on the Student and Instructor create and edit forms.
- Issues: none
- Original: `@Html.EditorFor(model => model.EnrollmentDate, new { htmlAttributes = new { @class = "form-control" } })`
- Fixed: `@Html.TextBoxFor(model => model.EnrollmentDate, "{0:dd-MM-yyyy}", new { @class = "form-control" })`

## Changes not made

### Started with no database: ContosoUniversity started and served its pages that need no data
- File: `ContosoUniversity/Program.cs (Line 1)`
- Severity: Low; category: runtime-verification
- Reason: There is no test project in the solution, so 0 tests ran, 0 passed, 0 failed. I started the app from a throwaway copy with the connection string emptied (start-1.log ends "start check: running"): GET / 200, /Home/Contact 200, /Students/Create 200 (layout, stylesheet links, script tags and form rendered), /Content/Site.css, /Scripts/jquery-1.10.2.js, /fonts/glyphicons-halflings-regular.woff and /favicon.ico 200. /Home/About, /Students, /Course and /Instructor answered 500 with "System.PlatformNotSupportedException: LocalDB is not supported on this platform." because there is no database here (the emptied connection string falls back to the EF6 LocalDb convention); that is the missing environment, not a code fault. Pages that read or write data, paging, create/edit/delete posts and the Application Insights channel were not run here. The runtime used here was the installed one (DOTNET_ROLL_FORWARD=Major).
- Suggested approach: Run the application against the real SQL Server database (ConnectionStrings:SchoolContext) and click through Students, Courses, Instructors and About.
- Issues: none

## Files changed

- Added: ContosoUniversity/Program.cs, appsettings.json, appsettings.Development.json, Views/_ViewImports.cshtml, Views/Shared/_ValidationScriptsPartial.cshtml, M-UPGRADE.md
- Rewritten: ContosoUniversity/ContosoUniversity.csproj, ContosoUniversity.sln (project type GUID), the four controllers, DAL/SchoolConfiguration.cs, DAL/SchoolContext.cs, DAL/SchoolInterceptorTransientErrors.cs, DAL/SchoolInitializer.cs, ViewModels/InstructorIndexData.cs
- Edited views: Shared/_Layout, Students/Index, Students/Create, Students/Edit, Course/Create, Course/Edit, Instructor/Create, Instructor/Edit
- Moved to wwwroot: Scripts/*, Content/*, fonts/*, favicon.ico
- Deleted: Global.asax, Global.asax.cs, Web.config, Web.Debug.config, Web.Release.config, Views/Web.config, packages.config, ApplicationInsights.config, App_Start/BundleConfig.cs, FilterConfig.cs, RouteConfig.cs

## Build, tests and target
- compile_code: `dotnet build ContosoUniversity/ContosoUniversity.csproj` compiled with 0 warnings and 0 errors (Razor views compile at build time).
- Tests: the solution has no test project, so 0 tests ran.
- Start: ran from a throwaway copy with the connection string emptied, ending `start check: running`; pages that need no data answered 200, data pages answered 500 for the missing LocalDB (no database here).
- Target check: check_target says the project holds net10.0.
- Not compiled or tested here: anything that needs the SQL Server database (data pages, posts, migrations), and Application Insights delivery.

## After the upgrade

- Replacements the migration required: System.Web.Mvc -> Microsoft.AspNetCore.Mvc (IActionResult, BadRequest/NotFound, Bind constructor, TryUpdateModelAsync); Global.asax/RouteConfig/FilterConfig -> Program.cs (MapControllerRoute, UseExceptionHandler); System.Web.Optimization bundles -> plain link/script tags; PagedList.Mvc -> X.PagedList.Mvc.Core; Application Insights Web packages -> Microsoft.ApplicationInsights.AspNetCore; web.config -> appsettings.json.
- The connection string in appsettings.json (ConnectionStrings:SchoolContext) is the LocalDb server (localdb)\mssqllocaldb with database ContosoUniversity.DAL.SchoolContext that the old EF6 convention used. Point it at the real SQL Server in production configuration. System.Data.SqlClient does not encrypt by default; if the server requires encryption add Encrypt=True and make sure the host trusts its certificate (or TrustServerCertificate=True).
- With an empty ConnectionStrings:SchoolContext the context falls back to the EF6 convention (LocalDb), as the old application did.
- Model binding of dd-MM-yyyy dates uses the server's current culture, as before; set the culture of the host (or add request localization) if the server culture differs from the users'.
- Application Insights: the old ApplicationInsights.config carried no InstrumentationKey; set ApplicationInsights:ConnectionString (or the APPLICATIONINSIGHTS_CONNECTION_STRING variable) to enable telemetry.
- Views/Shared/_Layout.cshtml still links to /Department, which has no controller (it was a dead link in the old application too).
- The solution has no test project; add controller tests (xUnit) with an integration test database when tests are wanted.
