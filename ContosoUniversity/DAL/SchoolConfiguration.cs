using System.Data.Entity;
using System.Data.Entity.Infrastructure;
using System.Data.Entity.SqlServer;

namespace ContosoUniversity.DAL
{
    public class SchoolConfiguration : DbConfiguration
    {
        public SchoolConfiguration()
        {
            // Replaces the <entityFramework> section of Web.config: ASP.NET Core does not read it.
            SetProviderServices("System.Data.SqlClient", SqlProviderServices.Instance);
            SetDefaultConnectionFactory(new LocalDbConnectionFactory("mssqllocaldb"));
            SetExecutionStrategy("System.Data.SqlClient", () => new SqlAzureExecutionStrategy());

            // Replaces the DbInterception.Add calls of Global.asax Application_Start.
            AddInterceptor(new SchoolInterceptorTransientErrors());
            AddInterceptor(new SchoolInterceptorLogging());
        }
    }
}
