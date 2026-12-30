# M-UPGRADE: Retest bug dotnet mssql db upg

## Job
- Application: Retest bug dotnet mssql db upg
- Component: Dotet10 mssql db test
- Stack: ASP.NET MVC
- Build tool: MSBuild (now the .NET SDK)
- Current version: 4.7 (ASP.NET MVC 5.2.3 on .NET Framework 4.7)
- Target version: 10.0 (ASP.NET Core MVC on .NET 10)

## Analysis summary
- totalIssues: 98
- criticalIssues: 7
- highIssues: 29
- mediumIssues: 48
- lowIssues: 14
- estimatedEffort: 50-80 hours
- migrationComplexity: Medium
- deprecatedApisFound: 40
- breakingChanges: 84
- compatibilityScore: 25
- Project info: {"projectType": "dotnet,mvc", "currentFramework": "ASP.NET MVC 5.2.3 on .NET Framework 4.7", "targetFramework": "ASP.NET Core MVC on .NET 10", "packagesAnalyzed": 25, "controllersFound": 4, "viewsFound": 22}

## Analysis issues
| id | severity | category | title | filePath | line | description | remediation |
|---|---|---|---|---|---|---|---|
| issue-1 | critical | project-configuration | Old-style .NET Framework 4.7 web project must become an SDK-style net10.0 web project | ContosoUniversity/ContosoUniversity.csproj | 18 | The project is a non-SDK csproj targeting .NET Framework v4.7 with OutputType Library, so it cannot be built or run by dotnet build on net10.0. | Replace the csproj with an SDK-style <Project Sdk="Microsoft.NET.Sdk.Web"> file with <TargetFramework>net10.0</TargetFramework> and remove ProjectTypeGuids, IISExpress, WebProjectProperties and the explicit Compile, Content and Reference item lists and replace packages.config with PackageReference items and keep the six migration .resx files as EmbeddedResource with DependentUpon so the EF6 migration resource names stay the same and add a Program.cs that holds the new startup and keep the single ContosoUniversity.sln entry pointing at the new csproj and move Content, Scripts and fonts to wwwroot. Database work: none, the upgrade does not touch any table. |
| issue-2 | high | project-configuration | Build imports of the old compiler packages | ContosoUniversity/ContosoUniversity.csproj | 3 | The csproj imports build props from the Microsoft.CodeDom.Providers.DotNetCompilerPlatform and Microsoft.Net.Compilers packages (a 2016 Roslyn compiler, C# 6) from the packages folder, which do not exist on the .NET 10 SDK build. | Delete the two Import lines for Microsoft.CodeDom.Providers.DotNetCompilerPlatform and Microsoft.Net.Compilers (lines 3-4) and rely on the compiler of the .NET 10 SDK. |
| issue-3 | high | project-configuration | EnsureNuGetPackageBuildImports target checks the packages folder | ContosoUniversity/ContosoUniversity.csproj | 326 | The EnsureNuGetPackageBuildImports target raises an error when ..\packages\...props files are missing, and the packages folder does not exist after PackageReference restore, so the build fails. | Remove the EnsureNuGetPackageBuildImports target (lines 326-332) and the NuGetPackageImportStamp property when the csproj is converted. |
| issue-4 | high | project-configuration | WebApplication.targets import and AspNetCompiler target | ContosoUniversity/ContosoUniversity.csproj | 303 | The project imports Microsoft.WebApplication.targets from Visual Studio and defines an MvcBuildViews target that calls AspNetCompiler, neither of which exists in an SDK-style Microsoft.NET.Sdk.Web build. | Remove the Microsoft.CSharp.targets and Microsoft.WebApplication.targets imports (lines 302-304) and the MvcBuildViews target with AspNetCompiler (lines 305-307) and let the Razor SDK compile the views. |
| issue-5 | critical | system-web | System.Web framework assembly references | ContosoUniversity/ContosoUniversity.csproj | 74 | The csproj references System.Web, System.Web.Extensions, System.Web.Routing, System.Web.Abstractions, System.Web.DynamicData, System.Web.ApplicationServices, System.Web.Entity, System.Web.Services and System.EnterpriseServices, which are not part of .NET 10. | Remove all System.Web* and System.EnterpriseServices Reference items (lines 67-69, 74-77, 80-81) and replace the code that used them with ASP.NET Core APIs from the Microsoft.NET.Sdk.Web shared framework. |
| issue-6 | medium | project-configuration | AssemblyInfo.cs duplicates SDK-generated assembly attributes | ContosoUniversity/Properties/AssemblyInfo.cs | 8 | The SDK-style project generates AssemblyTitle, AssemblyVersion and the other attributes itself, so the same attributes in AssemblyInfo.cs fail with CS0579 duplicate attribute errors. | Delete Properties/AssemblyInfo.cs and move the title, copyright and version values to csproj properties or set GenerateAssemblyInfo to false. |
| issue-7 | high | package-compatibility | Antlr 3.4.1.9004 has no .NET build | ContosoUniversity/packages.config | 3 | The Antlr package (Antlr3.Runtime) is a .NET Framework-only dependency of WebGrease and has no net6.0 or netstandard2.0 build, so it does not restore for net10.0. | Remove the Antlr package and its Antlr3.Runtime HintPath reference (csproj line 121) together with WebGrease. |
| issue-8 | high | data-access | EntityFramework 6.1.3 must move to 6.5.x | ContosoUniversity/packages.config | 5 | EntityFramework 6.1.3 only has net40 and net45 builds, so it does not run on .NET 10; EF 6.3 and later (6.5.x) run on modern .NET. | Add <PackageReference Include="EntityFramework" Version="6.5.1" /> and remove the EntityFramework and EntityFramework.SqlServer HintPath references (csproj lines 48-53) and add the System.Data.SqlClient package for the SqlClient types and keep the code-first model, SchoolContext and the six EF6 migrations as they are. Database work (separate, not done by the upgrade): none, the tables Student, Course, Department, Enrollment, Instructor, OfficeAssignment, CourseInstructor and __MigrationHistory stay as they are. |
| issue-9 | high | package-compatibility | Microsoft.ApplicationInsights 2.2.0 is a net45-only build | ContosoUniversity/packages.config | 8 | Microsoft.ApplicationInsights 2.2.0 has only net45 and older builds, so it restores through the .NET Framework fallback (NU1701) and is not compatible with net10.0. | Remove the package and add Microsoft.ApplicationInsights.AspNetCore (which brings a Microsoft.ApplicationInsights version with a netstandard2.0 build) and call builder.Services.AddApplicationInsightsTelemetry() in Program.cs and read the instrumentation key or connection string from appsettings.json, or remove telemetry if it is not wanted. |
| issue-10 | high | package-compatibility | Application Insights agent, collector and WindowsServer packages are net45-only | ContosoUniversity/packages.config | 9 | Microsoft.ApplicationInsights.Agent.Intercept, DependencyCollector, PerfCounterCollector, WindowsServer and WindowsServer.TelemetryChannel 2.x have only .NET Framework builds and are replaced by the AspNetCore package. | Remove the packages on lines 9-11 and 13-14 and their HintPath references (csproj lines 133-147) and rely on Microsoft.ApplicationInsights.AspNetCore for dependency and performance collection. |
| issue-11 | high | system-web | Microsoft.ApplicationInsights.Web depends on System.Web | ContosoUniversity/packages.config | 12 | Microsoft.ApplicationInsights.Web 2.2.0 is an HTTP module package bound to System.Web and has no .NET build. | Remove Microsoft.ApplicationInsights.Web and its HintPath reference (csproj line 148) and the ApplicationInsights.config file and add Microsoft.ApplicationInsights.AspNetCore with AddApplicationInsightsTelemetry(). |
| issue-12 | critical | package-compatibility | Microsoft.AspNet.Mvc 5.2.3 is replaced by ASP.NET Core MVC | ContosoUniversity/packages.config | 15 | Microsoft.AspNet.Mvc 5.2.3 (System.Web.Mvc) has no .NET build, so every controller and view that uses it fails to compile. | Remove the package and the System.Web.Mvc HintPath reference (csproj line 94) and use Microsoft.AspNetCore.Mvc from the Microsoft.NET.Sdk.Web shared framework with builder.Services.AddControllersWithViews() in Program.cs. |
| issue-13 | critical | package-compatibility | Microsoft.AspNet.Razor 3.2.3 is replaced by the Razor SDK | ContosoUniversity/packages.config | 16 | Microsoft.AspNet.Razor 3.2.3 (System.Web.Razor) has no .NET build and views are compiled by the Razor SDK on the target. | Remove the package and the System.Web.Razor HintPath reference (csproj line 101). |
| issue-14 | critical | package-compatibility | Microsoft.AspNet.Web.Optimization 1.1.3 has no .NET build | ContosoUniversity/packages.config | 17 | Microsoft.AspNet.Web.Optimization 1.1.3 (System.Web.Optimization) has no .NET build, so BundleConfig and Scripts.Render/Styles.Render do not compile. | Remove the package and the System.Web.Optimization HintPath reference (csproj line 98) and serve the files from wwwroot with script and link tags, adding LigerShark.WebOptimizer.Core only if bundling and minification are still wanted. |
| issue-15 | critical | package-compatibility | Microsoft.AspNet.WebPages 3.2.3 has no .NET build | ContosoUniversity/packages.config | 18 | Microsoft.AspNet.WebPages 3.2.3 (System.Web.WebPages, System.Web.Helpers, WebPages.Deployment, WebPages.Razor) has no .NET build. | Remove the package and the System.Web.Helpers, System.Web.WebPages, System.Web.WebPages.Deployment and System.Web.WebPages.Razor HintPath references (csproj lines 90, 105, 109, 113); the code uses none of System.Web.Helpers. |
| issue-16 | high | package-compatibility | Microsoft.CodeDom.Providers.DotNetCompilerPlatform is a build-only package for the old compiler | ContosoUniversity/packages.config | 19 | Microsoft.CodeDom.Providers.DotNetCompilerPlatform 1.0.3 is a net45 package used to compile views in ASP.NET and is unusable on .NET 10. | Remove the package and its HintPath reference (csproj line 54). |
| issue-17 | medium | package-compatibility | Microsoft.Net.Compilers 1.3.2 replaces the compiler | ContosoUniversity/packages.config | 21 | The development-only package Microsoft.Net.Compilers 1.3.2 replaces the SDK compiler with a C# 6 compiler and breaks the .NET 10 build. | Remove the package. |
| issue-18 | high | package-compatibility | Microsoft.Web.Infrastructure 1.0.0.0 has no .NET build | ContosoUniversity/packages.config | 22 | Microsoft.Web.Infrastructure is an ASP.NET module registration helper with a net40 build only. | Remove the package and its HintPath reference (csproj line 82). |
| issue-19 | medium | package-compatibility | Newtonsoft.Json 6.0.4 has no netstandard build | ContosoUniversity/packages.config | 24 | Newtonsoft.Json 6.0.4 has only net20 to net45 and portable builds, so it restores through the .NET Framework fallback (NU1701) on net10.0. | Add <PackageReference Include="Newtonsoft.Json" Version="13.0.3" /> only if the library is still used (no code in the project calls it) and remove the HintPath reference (csproj line 127) and the bindingRedirect in Web.config. |
| issue-20 | high | package-compatibility | PagedList 1.17.0.0 has no .NET Core build | ContosoUniversity/packages.config | 25 | PagedList 1.17.0.0 only has a net40 build and is used for ToPagedList on the student list, so it does not restore for net10.0. | Remove PagedList and its HintPath reference (csproj line 58) and add X.PagedList (the maintained .NET Standard successor with the same IPagedList and ToPagedList API) and change 'using PagedList;' in StudentsController to the X.PagedList namespace. |
| issue-21 | high | package-compatibility | PagedList.Mvc 4.5.0.0 is built on System.Web.Mvc | ContosoUniversity/packages.config | 26 | PagedList.Mvc 4.5.0.0 (PagedListPager helper) depends on System.Web.Mvc and has no .NET build. | Remove PagedList.Mvc and its HintPath reference (csproj line 61) and add X.PagedList.Mvc.Core and keep Content/PagedList.css as a stylesheet under wwwroot. |
| issue-22 | high | package-compatibility | WebGrease 1.5.2 has no .NET build | ContosoUniversity/packages.config | 28 | WebGrease 1.5.2 is the minifier behind System.Web.Optimization and has a .NET Framework build only. | Remove the package and its HintPath reference (csproj line 117) and the WebGrease binding redirect in Web.config. |
| issue-23 | high | mvc-migration | Global.asax must be replaced by Program.cs | ContosoUniversity/Global.asax | 5 | Global.asax with Inherits=MvcApplication is an ASP.NET System.Web file that is not read by ASP.NET Core. | Delete Global.asax and create Program.cs with WebApplication.CreateBuilder, AddControllersWithViews, UseStaticFiles, UseRouting, MapControllerRoute (name default, pattern {controller=Home}/{action=Index}/{id?}) and UseExceptionHandler. |
| issue-24 | critical | system-web | MvcApplication derives from System.Web.HttpApplication | ContosoUniversity/Global.asax.cs | 9 | MvcApplication inherits System.Web.HttpApplication and uses Application_Start, which does not exist on .NET 10. | Delete Global.asax.cs and move what Application_Start did into Program.cs (routes, filters, static files, EF interceptors). |
| issue-25 | medium | mvc-migration | AreaRegistration.RegisterAllAreas | ContosoUniversity/Global.asax.cs | 13 | AreaRegistration is a System.Web.Mvc type that does not exist on ASP.NET Core; the project has no areas. | Drop the call as there are no areas. |
| issue-26 | medium | data-access | EF6 TransientErrors interceptor registered in Application_Start | ContosoUniversity/Global.asax.cs | 17 | DbInterception.Add is called from Application_Start, which does not run on ASP.NET Core, so the interceptor would never be registered. | Register the interceptor in SchoolConfiguration (DbConfiguration) with AddInterceptor, or in Program.cs before the first context use. |
| issue-27 | medium | data-access | EF6 logging interceptor registered in Application_Start | ContosoUniversity/Global.asax.cs | 18 | DbInterception.Add(new SchoolInterceptorLogging()) is called from Application_Start, which does not run on ASP.NET Core. | Register the interceptor in SchoolConfiguration (DbConfiguration) with AddInterceptor, or in Program.cs before the first context use. |
| issue-28 | low | mvc-migration | IgnoreRoute for .axd resources | ContosoUniversity/App_Start/RouteConfig.cs | 13 | routes.IgnoreRoute with System.Web.Routing has no ASP.NET Core equivalent and .axd handlers do not exist there. | Remove the line. |
| issue-29 | high | mvc-migration | RouteConfig uses System.Web.Routing MapRoute | ContosoUniversity/App_Start/RouteConfig.cs | 15 | RouteCollection.MapRoute and UrlParameter.Optional come from System.Web.Mvc/System.Web.Routing and do not exist on ASP.NET Core. | Delete RouteConfig.cs and add app.MapControllerRoute(name: "default", pattern: "{controller=Home}/{action=Index}/{id?}") after UseRouting in Program.cs so the URLs stay the same. |
| issue-30 | high | mvc-migration | HandleErrorAttribute global filter | ContosoUniversity/App_Start/FilterConfig.cs | 10 | FilterConfig registers System.Web.Mvc.HandleErrorAttribute, which does not exist on ASP.NET Core. | Delete FilterConfig.cs and add app.UseExceptionHandler("/Home/Error") with an Error action (or UseStatusCodePages) in Program.cs and keep Views/Shared/Error.cshtml. |
| issue-31 | high | mvc-migration | System.Web.Optimization BundleConfig | ContosoUniversity/App_Start/BundleConfig.cs | 9 | BundleConfig uses ScriptBundle, StyleBundle and BundleCollection from System.Web.Optimization, which has no build for .NET 10. | Delete BundleConfig.cs and reference the files in wwwroot with link and script tags in the same order (jquery, jquery.validate*, modernizr, bootstrap then respond, bootstrap.css then site.css) or register the bundles with LigerShark.WebOptimizer.Core. |
| issue-32 | high | mvc-migration | HomeController uses System.Web.Mvc | ContosoUniversity/Controllers/HomeController.cs | 7 | HomeController derives from System.Web.Mvc.Controller, which is replaced by Microsoft.AspNetCore.Mvc. | Replace 'using System.Web.Mvc;' with 'using Microsoft.AspNetCore.Mvc;' and remove 'using System.Web;' and keep action names and routes. |
| issue-33 | high | mvc-migration | CourseController uses System.Web.Mvc | ContosoUniversity/Controllers/CourseController.cs | 8 | CourseController derives from System.Web.Mvc.Controller and uses SelectList from System.Web.Mvc. | Replace 'using System.Web.Mvc;' with 'using Microsoft.AspNetCore.Mvc;' and add 'using Microsoft.AspNetCore.Mvc.Rendering;' for SelectList and remove 'using System.Web;'. |
| issue-34 | high | mvc-migration | InstructorController uses System.Web.Mvc | ContosoUniversity/Controllers/InstructorController.cs | 8 | InstructorController derives from System.Web.Mvc.Controller and uses SelectList from System.Web.Mvc. | Replace 'using System.Web.Mvc;' with 'using Microsoft.AspNetCore.Mvc;' and add 'using Microsoft.AspNetCore.Mvc.Rendering;' for SelectList and remove 'using System.Web;'. |
| issue-35 | high | mvc-migration | StudentsController uses System.Web.Mvc | ContosoUniversity/Controllers/StudentsController.cs | 8 | StudentsController derives from System.Web.Mvc.Controller, which is replaced by Microsoft.AspNetCore.Mvc. | Replace 'using System.Web.Mvc;' with 'using Microsoft.AspNetCore.Mvc;' and remove 'using System.Web;'. |
| issue-36 | high | package-compatibility | ToPagedList from PagedList on the students list | ContosoUniversity/Controllers/StudentsController.cs | 65 | The Students index builds a PagedList.IPagedList with ToPagedList from the PagedList package, which has no .NET build. | Change 'using PagedList;' (line 11) to 'using X.PagedList;' and add 'using X.PagedList.Extensions;' if the version needs it and keep the call and the page size of 3. |
| issue-37 | medium | mvc-migration | TryUpdateModel with an include list | ContosoUniversity/Controllers/StudentsController.cs | 142 | TryUpdateModel(model, prefix, string[]) is synchronous System.Web.Mvc API; ASP.NET Core has only the async TryUpdateModelAsync. | Make EditPost async Task<IActionResult> and call await TryUpdateModelAsync<Student>(studentToUpdate, "", s => s.LastName, s => s.FirstMidName, s => s.EnrollmentDate) and keep the [HttpPost, ActionName("Edit")] attribute. |
| issue-38 | medium | mvc-migration | HttpStatusCodeResult in CourseController.Details | ContosoUniversity/Controllers/CourseController.cs | 30 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest(); and remove 'using System.Net;' if unused. |
| issue-39 | medium | mvc-migration | HttpStatusCodeResult in CourseController.Edit GET | ContosoUniversity/Controllers/CourseController.cs | 70 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-40 | medium | mvc-migration | HttpStatusCodeResult in CourseController.Delete GET | ContosoUniversity/Controllers/CourseController.cs | 103 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-41 | medium | mvc-migration | HttpStatusCodeResult in InstructorController.Details | ContosoUniversity/Controllers/InstructorController.cs | 60 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-42 | medium | mvc-migration | HttpStatusCodeResult in InstructorController.Edit GET | ContosoUniversity/Controllers/InstructorController.cs | 100 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-43 | medium | mvc-migration | HttpStatusCodeResult in InstructorController.Delete GET | ContosoUniversity/Controllers/InstructorController.cs | 133 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-44 | medium | mvc-migration | HttpStatusCodeResult in StudentsController.Details | ContosoUniversity/Controllers/StudentsController.cs | 73 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-45 | medium | mvc-migration | HttpStatusCodeResult in StudentsController.Edit GET | ContosoUniversity/Controllers/StudentsController.cs | 120 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-46 | medium | mvc-migration | HttpStatusCodeResult in StudentsController.EditPost | ContosoUniversity/Controllers/StudentsController.cs | 139 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-47 | medium | mvc-migration | HttpStatusCodeResult in StudentsController.Delete GET | ContosoUniversity/Controllers/StudentsController.cs | 165 | HttpStatusCodeResult does not exist in ASP.NET Core. | Replace with return BadRequest();. |
| issue-48 | medium | mvc-migration | HttpNotFound in CourseController.Details | ContosoUniversity/Controllers/CourseController.cs | 35 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-49 | medium | mvc-migration | HttpNotFound in CourseController.Edit GET | ContosoUniversity/Controllers/CourseController.cs | 75 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-50 | medium | mvc-migration | HttpNotFound in CourseController.Delete GET | ContosoUniversity/Controllers/CourseController.cs | 108 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-51 | medium | mvc-migration | HttpNotFound in InstructorController.Details | ContosoUniversity/Controllers/InstructorController.cs | 65 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-52 | medium | mvc-migration | HttpNotFound in InstructorController.Edit GET | ContosoUniversity/Controllers/InstructorController.cs | 105 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-53 | medium | mvc-migration | HttpNotFound in InstructorController.Delete GET | ContosoUniversity/Controllers/InstructorController.cs | 138 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-54 | medium | mvc-migration | HttpNotFound in StudentsController.Details | ContosoUniversity/Controllers/StudentsController.cs | 78 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-55 | medium | mvc-migration | HttpNotFound in StudentsController.Edit GET | ContosoUniversity/Controllers/StudentsController.cs | 125 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-56 | medium | mvc-migration | HttpNotFound in StudentsController.Delete GET | ContosoUniversity/Controllers/StudentsController.cs | 174 | HttpNotFound() does not exist on the ASP.NET Core Controller. | Replace with return NotFound();. |
| issue-57 | medium | mvc-migration | Bind(Include=...) in CourseController.Create | ContosoUniversity/Controllers/CourseController.cs | 52 | BindAttribute.Include is the System.Web.Mvc property; Microsoft.AspNetCore.Mvc.BindAttribute takes the property list in its constructor. | Change to [Bind("CourseID,Title,Credits,DepartmentID")] so the same properties are bound. |
| issue-58 | medium | mvc-migration | Bind(Include=...) in CourseController.Edit | ContosoUniversity/Controllers/CourseController.cs | 86 | BindAttribute.Include is the System.Web.Mvc property; Microsoft.AspNetCore.Mvc.BindAttribute takes the property list in its constructor. | Change to [Bind("CourseID,Title,Credits,DepartmentID")]. |
| issue-59 | medium | mvc-migration | Bind(Include=...) in InstructorController.Create | ContosoUniversity/Controllers/InstructorController.cs | 82 | BindAttribute.Include is the System.Web.Mvc property; Microsoft.AspNetCore.Mvc.BindAttribute takes the property list in its constructor. | Change to [Bind("ID,LastName,FirstMidName,HireDate")]. |
| issue-60 | medium | mvc-migration | Bind(Include=...) in InstructorController.Edit | ContosoUniversity/Controllers/InstructorController.cs | 116 | BindAttribute.Include is the System.Web.Mvc property; Microsoft.AspNetCore.Mvc.BindAttribute takes the property list in its constructor. | Change to [Bind("ID,LastName,FirstMidName,HireDate")]. |
| issue-61 | medium | mvc-migration | Bind(Include=...) in StudentsController.Create | ContosoUniversity/Controllers/StudentsController.cs | 94 | BindAttribute.Include is the System.Web.Mvc property; Microsoft.AspNetCore.Mvc.BindAttribute takes the property list in its constructor. | Change to [Bind("LastName,FirstMidName,EnrollmentDate")]. |
| issue-62 | medium | data-access | using System.Data.SqlClient in the logging interceptor | ContosoUniversity/DAL/SchoolInterceptorLogging.cs | 6 | System.Data.SqlClient is no longer part of the framework on .NET 10; the using fails to compile unless the System.Data.SqlClient package is referenced. | Add the System.Data.SqlClient package to the project (the same client EF 6.5 uses) or delete the unused using. |
| issue-63 | medium | data-access | using System.Data.SqlClient in the transient-error interceptor | ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs | 6 | System.Data.SqlClient is no longer part of the framework on .NET 10; SqlException and SqlError are used here. | Add the System.Data.SqlClient package to the project. |
| issue-64 | medium | data-access | Reflection on the private SqlError constructor | ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs | 44 | The test interceptor picks a non-public SqlError constructor with exactly 7 parameters by reflection and Single() throws on the SqlClient package build where the constructor set differs. | Check the constructors of SqlError in the referenced System.Data.SqlClient version and adjust the parameter lists or remove this dummy test-only interceptor and its registration. |
| issue-65 | medium | data-access | Reflection on the private SqlException constructor | ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs | 51 | The test interceptor picks a non-public SqlException constructor with exactly 4 parameters by reflection and Single() throws where the constructor set differs. | Check the constructors of SqlException in the referenced version and adjust the call or remove the dummy test-only interceptor. |
| issue-66 | low | configuration | webpages and validation appSettings in web.config | ContosoUniversity/Web.config | 13 | The webpages:Version, webpages:Enabled, ClientValidationEnabled and UnobtrusiveJavaScriptEnabled keys are read by System.Web.WebPages and have no effect on ASP.NET Core. | Delete the keys and load jquery.validate and jquery.validate.unobtrusive in the form views because client validation is on by default and the scripts must be on the page. |
| issue-67 | high | system-web | httpModules registers the Application Insights module | ContosoUniversity/Web.config | 21 | The system.web httpModules section is ignored by ASP.NET Core and ApplicationInsightsHttpModule needs System.Web. | Remove the httpModules section and the system.web compilation and httpRuntime elements and call AddApplicationInsightsTelemetry() in Program.cs. |
| issue-68 | low | configuration | Assembly binding redirects for System.Web assemblies | ContosoUniversity/Web.config | 25 | assemblyBinding redirects for System.Web.Mvc, WebPages, Helpers, Optimization, WebGrease and Newtonsoft.Json are not read on .NET 10 and name assemblies that are gone. | Delete the runtime section. |
| issue-69 | high | system-web | system.webServer modules for Application Insights | ContosoUniversity/Web.config | 55 | The managed module entry in system.webServer is applied by IIS to System.Web only and the module is not available to ASP.NET Core. | Remove the system.webServer modules and validation elements; keep a web.config generated by dotnet publish for the ASP.NET Core Module if the application is hosted in IIS. |
| issue-70 | low | configuration | system.codedom compiler providers | ContosoUniversity/Web.config | 60 | The system.codedom section configures the DotNetCompilerPlatform providers for ASP.NET view compilation and is ignored on .NET 10. | Delete the section. |
| issue-71 | high | data-access | entityFramework configuration section is not read on .NET 10 | ContosoUniversity/Web.config | 66 | EF6 on .NET does not read the entityFramework section of web.config, so the providers and the default connection factory configured there are lost. | Delete the configSections entry (line 9) and the entityFramework section and put the provider registration in the existing SchoolConfiguration DbConfiguration class: SetProviderServices("System.Data.SqlClient", SqlProviderServices.Instance) and keep the SqlAzureExecutionStrategy there and register the interceptors there. Database work (separate, not done by the upgrade): none, no table changes. |
| issue-72 | high | configuration | No connection string: the database comes from the default LocalDB connection factory | ContosoUniversity/Web.config | 72 | web.config has no connectionStrings section and SchoolContext finds its database (ContosoUniversity.DAL.SchoolContext on mssqllocaldb) only through the entityFramework defaultConnectionFactory, which is not read on .NET 10, so the context connects to another server or database. | Add a ConnectionStrings:SchoolContext entry to appsettings.json (Server=(localdb)\mssqllocaldb;Database=ContosoUniversity.DAL.SchoolContext;Integrated Security=true, or the production server) and give SchoolContext a constructor that passes it to base(nameOrConnectionString) and register the context per request from IConfiguration in Program.cs, or call SetDefaultConnectionFactory in the DbConfiguration; System.Data.SqlClient keeps the old Encrypt default so no Encrypt keyword is needed unless the client is moved to Microsoft.Data.SqlClient. Database work (separate, not done by the upgrade): none for the tables; the existing database and its __MigrationHistory table stay and the target server must be reachable with that name. |
| issue-73 | medium | package-compatibility | ApplicationInsights.config is read only by the System.Web SDK | ContosoUniversity/ApplicationInsights.config | 0 | ApplicationInsights.config lists initializers and modules from Microsoft.AI.Web, Microsoft.AI.WindowsServer and Microsoft.AI.DependencyCollector that do not exist on ASP.NET Core. | Delete the file and its Content item and move the instrumentation key or connection string to appsettings.json (ApplicationInsights section). |
| issue-74 | high | mvc-migration | Views/Web.config Razor host configuration | ContosoUniversity/Views/Web.config | 0 | Views/Web.config defines System.Web.Mvc.WebViewPage, the Razor host factory, the namespaces (System.Web.Mvc, System.Web.Optimization, System.Web.Routing) and the BlockViewHandler, none of which ASP.NET Core reads. | Delete Views/Web.config and add Views/_ViewImports.cshtml with '@using ContosoUniversity', '@using ContosoUniversity.Models', '@using ContosoUniversity.ViewModels' and '@addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers'. |
| issue-75 | low | configuration | Web.Release.config transform | ContosoUniversity/Web.Release.config | 18 | Web.Release.config holds web.config xdt transforms that do not apply to appsettings.json. | Delete Web.Debug.config and Web.Release.config and add appsettings.Production.json for per-environment values. |
| issue-76 | high | mvc-migration | Layout uses Styles.Render and Scripts.Render | ContosoUniversity/Views/Shared/_Layout.cshtml | 7 | Styles.Render and Scripts.Render come from System.Web.Optimization and do not compile in Razor on ASP.NET Core. | Replace lines 7, 8, 41 and 42 with link and script tags on wwwroot/css/bootstrap.css, wwwroot/css/site.css, wwwroot/js/modernizr-2.6.2.js, wwwroot/js/jquery-1.10.2.js, wwwroot/js/bootstrap.js and wwwroot/js/respond.js in the same order and keep RenderSection("scripts", required: false). |
| issue-77 | medium | mvc-migration | Scripts.Render in Course/Create | ContosoUniversity/Views/Course/Create.cshtml | 63 | Scripts.Render does not exist on ASP.NET Core. | Replace with script tags for ~/js/jquery.validate.js and ~/js/jquery.validate.unobtrusive.js or a _ValidationScriptsPartial. |
| issue-78 | medium | mvc-migration | Scripts.Render in Course/Edit | ContosoUniversity/Views/Course/Edit.cshtml | 57 | Scripts.Render does not exist on ASP.NET Core. | Replace with script tags for the jquery.validate files in wwwroot/js. |
| issue-79 | medium | mvc-migration | Scripts.Render in Instructor/Create | ContosoUniversity/Views/Instructor/Create.cshtml | 55 | Scripts.Render does not exist on ASP.NET Core. | Replace with script tags for the jquery.validate files in wwwroot/js. |
| issue-80 | medium | mvc-migration | Scripts.Render in Instructor/Edit | ContosoUniversity/Views/Instructor/Edit.cshtml | 57 | Scripts.Render does not exist on ASP.NET Core. | Replace with script tags for the jquery.validate files in wwwroot/js. |
| issue-81 | medium | mvc-migration | Scripts.Render in Students/Create | ContosoUniversity/Views/Students/Create.cshtml | 55 | Scripts.Render does not exist on ASP.NET Core. | Replace with script tags for the jquery.validate files in wwwroot/js. |
| issue-82 | medium | mvc-migration | Scripts.Render in Students/Edit | ContosoUniversity/Views/Students/Edit.cshtml | 57 | Scripts.Render does not exist on ASP.NET Core. | Replace with script tags for the jquery.validate files in wwwroot/js. |
| issue-83 | medium | mvc-migration | EditorFor htmlAttributes lost in Course/Create | ContosoUniversity/Views/Course/Create.cshtml | 21 | The anonymous htmlAttributes view data of Html.EditorFor is not applied to the input by ASP.NET Core, so the form-control class disappears silently. | Replace lines 21, 29 and 37 with <input asp-for="..." class="form-control" /> Tag Helpers and keep the ValidationMessageFor lines. |
| issue-84 | medium | mvc-migration | EditorFor htmlAttributes lost in Course/Edit | ContosoUniversity/Views/Course/Edit.cshtml | 23 | The anonymous htmlAttributes view data of Html.EditorFor is not applied to the input by ASP.NET Core, so the form-control class disappears silently. | Replace lines 23 and 31 with <input asp-for="..." class="form-control" /> Tag Helpers. |
| issue-85 | medium | mvc-migration | EditorFor htmlAttributes lost in Instructor/Create | ContosoUniversity/Views/Instructor/Create.cshtml | 21 | The anonymous htmlAttributes view data of Html.EditorFor is not applied to the input by ASP.NET Core, so the form-control class disappears silently. | Replace lines 21, 29 and 37 with <input asp-for="..." class="form-control" /> Tag Helpers. |
| issue-86 | medium | mvc-migration | EditorFor htmlAttributes lost in Instructor/Edit | ContosoUniversity/Views/Instructor/Edit.cshtml | 23 | The anonymous htmlAttributes view data of Html.EditorFor is not applied to the input by ASP.NET Core, so the form-control class disappears silently. | Replace lines 23, 31 and 39 with <input asp-for="..." class="form-control" /> Tag Helpers. |
| issue-87 | medium | mvc-migration | EditorFor htmlAttributes lost in Students/Create | ContosoUniversity/Views/Students/Create.cshtml | 21 | The anonymous htmlAttributes view data of Html.EditorFor is not applied to the input by ASP.NET Core, so the form-control class disappears silently. | Replace lines 21, 29 and 37 with <input asp-for="..." class="form-control" /> Tag Helpers (type="date" for EnrollmentDate keeps the dd-MM-yyyy DisplayFormat in mind). |
| issue-88 | medium | mvc-migration | EditorFor htmlAttributes lost in Students/Edit | ContosoUniversity/Views/Students/Edit.cshtml | 23 | The anonymous htmlAttributes view data of Html.EditorFor is not applied to the input by ASP.NET Core, so the form-control class disappears silently. | Replace lines 23, 31 and 39 with <input asp-for="..." class="form-control" /> Tag Helpers. |
| issue-89 | high | package-compatibility | PagedList.Mvc pager in Students/Index | ContosoUniversity/Views/Students/Index.cshtml | 2 | The view uses @using PagedList.Mvc and Html.PagedListPager from the System.Web.Mvc-based package. | Change the model to X.PagedList.IPagedList<ContosoUniversity.Models.Student> and the using to X.PagedList.Mvc.Core and keep the @Html.PagedListPager(Model, page => Url.Action("Index", new { page, sortOrder = ViewBag.CurrentSort, currentFilter = ViewBag.CurrentFilter })) call at line 62. |
| issue-90 | low | static-files | Content/bootstrap.css must move to wwwroot | ContosoUniversity/Content/bootstrap.css | 0 | Only files under wwwroot are served by ASP.NET Core, so Content/bootstrap.css (bootstrap 3.0.0, with bootstrap.min.css) returns 404; it also loads fonts from ../fonts. | Move Content/bootstrap.css and bootstrap.min.css to wwwroot/css at the same version and move the fonts folder to wwwroot/fonts so the ../fonts url() paths still work and add app.UseStaticFiles(). |
| issue-91 | low | static-files | Content/Site.css must move to wwwroot | ContosoUniversity/Content/Site.css | 0 | Content/Site.css (with PagedList.css) is outside wwwroot and is not served. | Move Content/Site.css and Content/PagedList.css to wwwroot/css. |
| issue-92 | low | static-files | Scripts/jquery-1.10.2.js must move to wwwroot | ContosoUniversity/Scripts/jquery-1.10.2.js | 0 | Scripts/jquery-1.10.2.js (with the .min.js and .min.map files) is outside wwwroot and is not served. | Move the jquery-1.10.2 files to wwwroot/js at the same version and leave out the intellisense file. |
| issue-93 | low | static-files | Scripts/jquery.validate.js must move to wwwroot | ContosoUniversity/Scripts/jquery.validate.js | 0 | Scripts/jquery.validate*.js is outside wwwroot and is not served. | Move jquery.validate.js and jquery.validate.min.js to wwwroot/js and leave out the vsdoc file. |
| issue-94 | low | static-files | Scripts/jquery.validate.unobtrusive.js must move to wwwroot | ContosoUniversity/Scripts/jquery.validate.unobtrusive.js | 0 | Scripts/jquery.validate.unobtrusive.js is outside wwwroot and is not served. | Move jquery.validate.unobtrusive.js and the .min.js file to wwwroot/js at the same version. |
| issue-95 | low | static-files | Scripts/modernizr-2.6.2.js must move to wwwroot | ContosoUniversity/Scripts/modernizr-2.6.2.js | 0 | Scripts/modernizr-2.6.2.js is outside wwwroot and is not served. | Move the file to wwwroot/js. |
| issue-96 | low | static-files | Scripts/bootstrap.js must move to wwwroot | ContosoUniversity/Scripts/bootstrap.js | 0 | Scripts/bootstrap.js (with bootstrap.min.js) is outside wwwroot and is not served. | Move bootstrap.js and bootstrap.min.js to wwwroot/js. |
| issue-97 | low | static-files | Scripts/respond.js must move to wwwroot | ContosoUniversity/Scripts/respond.js | 0 | Scripts/respond.js (with respond.min.js) is outside wwwroot and is not served. | Move respond.js and respond.min.js to wwwroot/js. |
| issue-98 | low | static-files | fonts folder must move to wwwroot | ContosoUniversity/fonts/glyphicons-halflings-regular.woff | 0 | The glyphicons fonts (eot, svg, ttf, woff) are outside wwwroot and are not served, so the glyph icons of bootstrap.css do not render. | Move the four glyphicons-halflings-regular files and favicon.ico to wwwroot (fonts under wwwroot/fonts). |

## Dependencies
- Incompatible: none listed in the analysis report.
- Upgradeable: EntityFramework 6.1.3, Newtonsoft.Json 6.0.4, Microsoft.ApplicationInsights 2.2.0
- Build-tool analysis: the old non-SDK csproj (MSBuild, packages.config) became an SDK-style Microsoft.NET.Sdk.Web project with PackageReference items; built with dotnet build.

## Transformation summary
- updatesCompleted: 18
- updatesFailed: 1
- filesModified: 79
- successRate: 95
- description: Replaced the .NET Framework 4.7 project with one SDK-style Microsoft.NET.Sdk.Web project targeting net10.0 (EF6 6.5.1 kept, System.Web, bundling, Global.asax and web.config removed, Program.cs and appsettings.json added, static files moved to wwwroot, controllers and views ported); it builds with 0 errors and 8 CS0618 warnings (System.Data.SqlClient is marked obsolete in favour of Microsoft.Data.SqlClient). The repository has no test project, so no tests ran; the application started from a throwaway copy with no database and its non-data pages answered 200, while pages that read data need the database.

## Changes made
### Rewrite the project file as an SDK-style net10.0 web project
- filePath: ContosoUniversity/ContosoUniversity.csproj (Line 1)
- severity: Critical
- category: project-configuration
- impact: The project now builds with dotnet build on .NET 10. The compiler imports, EnsureNuGetPackageBuildImports, WebApplication.targets, AspNetCompiler, System.Web references, AssemblyInfo.cs, packages.config and the packages with no .NET build (Antlr, WebGrease, AspNet.Mvc/Razor/WebPages/Web.Optimization, Microsoft.Web.Infrastructure, CodeDom providers, Net.Compilers, Newtonsoft.Json 6.0.4 which no code uses) are gone. The six migration .resx files stay embedded with DependentUpon.
- issueIds: issue-1, issue-2, issue-3, issue-4, issue-5, issue-6, issue-7, issue-12, issue-13, issue-14, issue-15, issue-16, issue-17, issue-18, issue-19, issue-22
- originalCode: '<TargetFrameworkVersion>v4.7</TargetFrameworkVersion> ... <Reference Include="System.Web" /> ... <package id="Microsoft.AspNet.Mvc" version="5.2.3" />'
- fixedCode: '<Project Sdk="Microsoft.NET.Sdk.Web"> ... <TargetFramework>net10.0</TargetFramework> ... <PackageReference Include="EntityFramework" Version="6.5.1" />'

### Entity Framework 6.5.1 with the System.Data.SqlClient package
- filePath: ContosoUniversity/ContosoUniversity.csproj (Line 16)
- severity: High
- category: data-access
- impact: EF6 stays (no port to EF Core) and runs on .NET 10; System.Data.SqlClient is referenced so the interceptors compile.
- issueIds: issue-8, issue-62, issue-63
- originalCode: '<package id="EntityFramework" version="6.1.3" targetFramework="net452" />'
- fixedCode: '<PackageReference Include="EntityFramework" Version="6.5.1" />\n<PackageReference Include="System.Data.SqlClient" Version="4.9.0" />'

### Application Insights moved to Microsoft.ApplicationInsights.AspNetCore
- filePath: ContosoUniversity/Program.cs (Line 11)
- severity: High
- category: package-compatibility
- impact: The net45 Application Insights packages, the System.Web HTTP module registrations in Web.config and ApplicationInsights.config are removed; telemetry is added with AddApplicationInsightsTelemetry() and an (empty) ApplicationInsights:ConnectionString setting in appsettings.json.
- issueIds: issue-9, issue-10, issue-11, issue-67, issue-69, issue-73
- originalCode: '<httpModules><add name="ApplicationInsightsWebTracking" type="Microsoft.ApplicationInsights.Web.ApplicationInsightsHttpModule, Microsoft.AI.Web" /></httpModules>'
- fixedCode: 'builder.Services.AddApplicationInsightsTelemetry();'

### Global.asax, RouteConfig, FilterConfig and BundleConfig replaced by Program.cs
- filePath: ContosoUniversity/Program.cs (Line 8)
- severity: High
- category: mvc-migration
- impact: Application start, routing (same {controller}/{action}/{id} template and Home/Index default), the error handler and static files are set up in Program.cs. HandleErrorAttribute becomes UseExceptionHandler("/Home/Error") with a new Home/Error action that renders the existing Views/Shared/Error.cshtml. AreaRegistration and the .axd ignore route are dropped (no areas, no handlers). Bundles become plain link and script tags.
- issueIds: issue-23, issue-24, issue-25, issue-28, issue-29, issue-30, issue-31
- originalCode: 'public class MvcApplication : System.Web.HttpApplication { protected void Application_Start() { AreaRegistration.RegisterAllAreas(); FilterConfig.RegisterGlobalFilters(GlobalFilters.Filters); RouteConfig.RegisterRoutes(R'
- fixedCode: 'builder.Services.AddControllersWithViews();\n...\napp.UseExceptionHandler("/Home/Error");\napp.UseStaticFiles();\napp.UseRouting();\napp.MapControllerRoute(name: "Default", pattern: "{controller=Home}/{action=Index}/{id?}");'

### EF6 provider, execution strategy and interceptors registered in code
- filePath: ContosoUniversity/DAL/SchoolConfiguration.cs (Line 14)
- severity: High
- category: data-access
- impact: EF6 on .NET does not read the entityFramework section of web.config nor run Application_Start. SchoolConfiguration now sets the SqlClient provider factory and services, keeps SqlAzureExecutionStrategy and registers both interceptors with AddInterceptor.
- issueIds: issue-26, issue-27, issue-71
- originalCode: 'DbInterception.Add(new SchoolInterceptorTransientErrors());\nDbInterception.Add(new SchoolInterceptorLogging());'
- fixedCode: 'SetProviderFactory("System.Data.SqlClient", SqlClientFactory.Instance);\nSetProviderServices("System.Data.SqlClient", SqlProviderServices.Instance);\nAddInterceptor(new SchoolInterceptorTransientErrors());\nAddInterceptor(n'

### Explicit connection string for SchoolContext
- filePath: ContosoUniversity/DAL/SchoolContext.cs (Line 14)
- severity: High
- category: configuration
- impact: The old LocalDB default connection factory is no longer read, so ConnectionStrings:SchoolContext in appsettings.json names the same LocalDB database (ContosoUniversity.DAL.SchoolContext, with MultipleActiveResultSets as the old factory set). SchoolContext takes it in its constructor and is registered scoped (one per request); controllers receive it by constructor injection and no longer dispose it themselves. The connection opens only on first use, as before. The database and its tables are untouched.
- issueIds: issue-72
- originalCode: 'private SchoolContext db = new SchoolContext();'
- fixedCode: 'public SchoolContext(string connectionString) : base(new SqlConnection(connectionString), contextOwnsConnection: true)\n...\nbuilder.Services.AddScoped(_ => new SchoolContext(connectionString));'

### Transient-error test interceptor fits the SqlError constructor of System.Data.SqlClient on .NET
- filePath: ContosoUniversity/DAL/SchoolInterceptorTransientErrors.cs (Line 45)
- severity: Medium
- category: data-access
- impact: The package has no 7-parameter SqlError constructor, so Single() would throw when the '%Throw%' search ran. The 8-parameter constructor is used; I ran the same reflection code against System.Data.SqlClient 4.9.0 in a throwaway project and it built a SqlException (number 20).
- issueIds: issue-64, issue-65
- originalCode: '.Where(c => c.GetParameters().Count() == 7).Single();\nsqlErrorCtor.Invoke(new object[] { sqlErrorNumber, (byte)0, (byte)0, "", "", "", 1 });'
- fixedCode: '.Where(c => c.GetParameters().Count() == 8).Single();\nsqlErrorCtor.Invoke(new object[] { sqlErrorNumber, (byte)0, (byte)0, "", "", "", 1, null });'

### PagedList replaced by X.PagedList
- filePath: ContosoUniversity/Controllers/StudentsController.cs (Line 10)
- severity: High
- category: package-compatibility
- impact: Student paging keeps ToPagedList with page size 3 and the same pager call in the view; PagedList.css moved to wwwroot/Content.
- issueIds: issue-20, issue-21, issue-36, issue-89
- originalCode: 'using PagedList;  /  @model PagedList.IPagedList<...>  /  @using PagedList.Mvc;'
- fixedCode: 'using X.PagedList;\nusing X.PagedList.Extensions;  /  @model X.PagedList.IPagedList<...>  /  @using X.PagedList.Mvc.Core;'

### Controllers moved to Microsoft.AspNetCore.Mvc
- filePath: ContosoUniversity/Controllers/CourseController.cs (Line 6)
- severity: High
- category: mvc-migration
- impact: All four controllers use Microsoft.AspNetCore.Mvc (and Rendering for SelectList), IActionResult, and the injected SchoolContext. Action names, routes, parameters and [HttpPost]/[ValidateAntiForgeryToken] attributes are unchanged.
- issueIds: issue-32, issue-33, issue-34, issue-35
- originalCode: 'using System.Web.Mvc;  ...  public ActionResult Index()'
- fixedCode: 'using Microsoft.AspNetCore.Mvc;\nusing Microsoft.AspNetCore.Mvc.Rendering;  ...  public IActionResult Index()'

### HttpStatusCodeResult and HttpNotFound replaced by BadRequest() and NotFound()
- filePath: ContosoUniversity/Controllers/CourseController.cs (Line 34)
- severity: Medium
- category: mvc-migration
- impact: Same 400 and 404 results in Course, Instructor and Students controllers.
- issueIds: issue-38, issue-39, issue-40, issue-41, issue-42, issue-43, issue-44, issue-45, issue-46, issue-47, issue-48, issue-49, issue-50, issue-51, issue-52, issue-53, issue-54, issue-55, issue-56
- originalCode: 'return new HttpStatusCodeResult(HttpStatusCode.BadRequest);\nreturn HttpNotFound();'
- fixedCode: 'return BadRequest();\nreturn NotFound();'

### Bind(Include=...) changed to the constructor form
- filePath: ContosoUniversity/Controllers/CourseController.cs (Line 56)
- severity: Medium
- category: mvc-migration
- impact: The same properties are bound on Course, Instructor and Student create/edit posts.
- issueIds: issue-57, issue-58, issue-59, issue-60, issue-61
- originalCode: '[Bind(Include = "CourseID,Title,Credits,DepartmentID")]'
- fixedCode: '[Bind("CourseID,Title,Credits,DepartmentID")]'

### TryUpdateModel replaced by TryUpdateModelAsync
- filePath: ContosoUniversity/Controllers/StudentsController.cs (Line 148)
- severity: Medium
- category: mvc-migration
- impact: EditPost is async and updates only LastName, FirstMidName and EnrollmentDate, as before.
- issueIds: issue-37
- originalCode: 'if (TryUpdateModel(studentToUpdate, "", new string[] { "LastName", "FirstMidName", "EnrollmentDate" }))'
- fixedCode: 'if (await TryUpdateModelAsync<Student>(studentToUpdate, "", s => s.LastName, s => s.FirstMidName, s => s.EnrollmentDate))'

### web.config settings, binding redirects, codedom and transforms removed; Views/_ViewImports.cshtml added
- filePath: ContosoUniversity/Views/_ViewImports.cshtml (Line 1)
- severity: Medium
- category: configuration
- impact: Web.config, Web.Debug.config, Web.Release.config and Views/Web.config are deleted. The webpages/validation appSettings have no effect on ASP.NET Core (client validation is on by default and the forms now load the jquery.validate scripts). The connection string and telemetry settings live in appsettings.json; per-environment values go in appsettings.<Environment>.json. _ViewImports.cshtml carries the namespaces and the tag helper registration.
- issueIds: issue-66, issue-68, issue-70, issue-74, issue-75
- originalCode: '<pages pageBaseType="System.Web.Mvc.WebViewPage"> ... <add key="ClientValidationEnabled" value="true" />'
- fixedCode: '@using ContosoUniversity\n@using ContosoUniversity.Models\n@using ContosoUniversity.ViewModels\n@addTagHelper *, Microsoft.AspNetCore.Mvc.TagHelpers'

### Styles.Render and Scripts.Render replaced by link and script tags
- filePath: ContosoUniversity/Views/Shared/_Layout.cshtml (Line 7)
- severity: High
- category: mvc-migration
- impact: The layout loads bootstrap.css, Site.css, modernizr, jquery, bootstrap and respond in the bundle order; the six create/edit views load jquery.validate and jquery.validate.unobtrusive in their scripts section.
- issueIds: issue-76, issue-77, issue-78, issue-79, issue-80, issue-81, issue-82
- originalCode: '@Styles.Render("~/Content/css")\n@Scripts.Render("~/bundles/jqueryval")'
- fixedCode: '<link href="~/Content/bootstrap.css" rel="stylesheet" type="text/css" />\n<script src="~/Scripts/jquery.validate.js"></script>'

### EditorFor with htmlAttributes replaced by input tag helpers
- filePath: ContosoUniversity/Views/Course/Create.cshtml (Line 21)
- severity: Medium
- category: mvc-migration
- impact: The form-control class stays on every input in the Course, Instructor and Students create/edit views; the ValidationMessageFor lines are kept.
- issueIds: issue-83, issue-84, issue-85, issue-86, issue-87, issue-88
- originalCode: '@Html.EditorFor(model => model.CourseID, new { htmlAttributes = new { @class = "form-control" } })'
- fixedCode: '<input asp-for="CourseID" class="form-control" />'

### Content, Scripts, fonts and favicon moved to wwwroot
- filePath: ContosoUniversity/wwwroot/Content/Site.css (Line 1)
- severity: Low
- category: static-files
- impact: bootstrap 3.0.0, Site.css, PagedList.css, jQuery 1.10.2, jquery.validate, unobtrusive, modernizr, bootstrap.js, respond, the glyphicons fonts and favicon.ico are served by UseStaticFiles at the same /Content, /Scripts and /fonts paths; the jQuery intellisense and validate-vsdoc design-time files were removed.
- issueIds: issue-90, issue-91, issue-92, issue-93, issue-94, issue-95, issue-96, issue-97, issue-98
- originalCode: 'ContosoUniversity/Content/Site.css, ContosoUniversity/Scripts/*.js, ContosoUniversity/fonts/*'
- fixedCode: 'ContosoUniversity/wwwroot/Content/Site.css, wwwroot/Scripts/*.js, wwwroot/fonts/*'

### Solution project type GUID set to the SDK-style C# project type
- filePath: ContosoUniversity.sln (Line 6)
- severity: Low
- category: project-configuration
- impact: The single solution entry still points at ContosoUniversity/ContosoUniversity.csproj; the project GUID is unchanged.
- issueIds: none
- originalCode: 'Project("{FAE04EC0-301F-11D3-BF4B-00C04F79EFBC}")'
- fixedCode: 'Project("{9A19103F-16F7-4668-BE54-9A1E7A4F7556}")'

### Unused using System.Web removed
- filePath: ContosoUniversity/ViewModels/InstructorIndexData.cs (Line 1)
- severity: Low
- category: system-web
- impact: No System.Web namespace is referenced anywhere in the code.
- issueIds: none
- originalCode: 'using System.Web;'
- fixedCode: '(removed)'

## Changes not made
### Started with no database: ContosoUniversity answers its pages with no connection string
- filePath: ContosoUniversity/Program.cs (Line 1)
- severity: Medium
- category: runtime
- failureReason: No test project exists in the repository, so 0 tests ran, 0 passed, 0 failed. I started the application from a throwaway copy with the connection string emptied; the last log ends 'start check: running'. GET / 200, /Home/Contact 200, /Students/Create 200, /Instructor/Create 200 with the layout (title, menu, stylesheet links), and /Content/Site.css, /Scripts/jquery-1.10.2.js, /fonts/glyphicons-halflings-regular.woff and /favicon.ico 200. /Home/About, /Students, /Course, /Course/Create and /Instructor answered 500 only because they read data: 'ProviderIncompatibleException: The provider did not return a ProviderManifestToken string ... Could not determine storage version; a valid storage connection or a version hint is required' (the emptied connection string). Not run here: reading or writing data, create/edit/delete posts, paging and sorting, the migrations, telemetry, and the connection to LocalDB. The target runtime (.NET 10) was used.
- suggestedApproach: Run the application against its SQL Server / LocalDB database and walk the Students, Course, Instructor and About pages, including a create, edit and delete.
- issueIds: none

## Files changed
- Added: ContosoUniversity/Program.cs, ContosoUniversity/appsettings.json, ContosoUniversity/Views/_ViewImports.cshtml, M-UPGRADE.md
- Moved to wwwroot (old path deleted, new path added): Content/{bootstrap.css, bootstrap.min.css, PagedList.css, Site.css}, Scripts/{bootstrap.js, bootstrap.min.js, jquery-1.10.2.js, jquery-1.10.2.min.js, jquery-1.10.2.min.map, jquery.validate.js, jquery.validate.min.js, jquery.validate.unobtrusive.js, jquery.validate.unobtrusive.min.js, modernizr-2.6.2.js, respond.js, respond.min.js}, fonts/glyphicons-halflings-regular.{eot,svg,ttf,woff}, favicon.ico (all under ContosoUniversity/)
- Modified: ContosoUniversity.sln, ContosoUniversity/ContosoUniversity.csproj, the four controllers, DAL/SchoolConfiguration.cs, DAL/SchoolContext.cs, DAL/SchoolInitializer.cs, DAL/SchoolInterceptorTransientErrors.cs, ViewModels/InstructorIndexData.cs, Views/Shared/_Layout.cshtml, Views/Students/Index.cshtml and the Create/Edit views of Course, Instructor and Students
- Deleted: Global.asax, Global.asax.cs, Web.config, Web.Debug.config, Web.Release.config, packages.config, ApplicationInsights.config, Views/Web.config, App_Start/{RouteConfig,FilterConfig,BundleConfig}.cs, Properties/AssemblyInfo.cs, Scripts/jquery-1.10.2.intellisense.js, Scripts/jquery.validate-vsdoc.js (all under ContosoUniversity/)


## Build, tests and target
- compile_code: dotnet build ContosoUniversity.sln compiled with 0 errors and 8 CS0618 warnings (System.Data.SqlClient obsolete notice).
- Nothing was left out of the compile.
- Tests: the repository has no test project; 0 tests ran.
- Start check: started from a throwaway copy with the connection string emptied; non-data pages answered 200, data pages answered 500 only for the missing database.
- Target check: check_target reported the project at net10.0.
- Not compiled or tested here: anything that needs the SQL Server / LocalDB database (data pages, posts, EF migrations) and telemetry.

## After the upgrade
- System.Web.Mvc, System.Web.Optimization (bundling), Global.asax, RouteConfig, FilterConfig, HandleErrorAttribute and Web.config were replaced by ASP.NET Core MVC, plain link/script tags on wwwroot files (no minification or versioned bundle URL any more; add LigerShark.WebOptimizer.Core if bundling is wanted), Program.cs, UseExceptionHandler and appsettings.json.
- Entity Framework stays on EF6 (6.5.1) with System.Data.SqlClient 4.9.0 (marked obsolete by Microsoft but not removed); code-based SchoolConfiguration replaces the entityFramework config section. Moving to Microsoft.Data.SqlClient or EF Core is a separate decision.
- Set ConnectionStrings:SchoolContext in appsettings.json (or appsettings.Production.json / environment variables) for the real server; the checked-in value is the old LocalDB default (Integrated Security, so it only works on Windows). System.Data.SqlClient keeps the old Encrypt default, so no Encrypt keyword was added.
- The paging library PagedList/PagedList.Mvc was replaced by X.PagedList / X.PagedList.Mvc.Core 10.5.9; X.PagedList.Mvc.Core 10.5.9 and Microsoft.ApplicationInsights.AspNetCore 2.22.0 were restored and built here.
- In ASP.NET Core ViewBag keys are case-insensitive, so the Students list view's ViewBag.CurrentSort now picks up the value the controller stores as ViewBag.Currentsort, and the pager links carry the sort order.
- The layout still links to /Department, which has no controller (as in the old application) and returns 404.
- Application Insights needs ApplicationInsights:ConnectionString in appsettings.json; it is empty, so no telemetry is sent until it is set.
- The analysis report also suggests adding an xUnit project; none existed and none was added, because the controller tests would need the application's database.