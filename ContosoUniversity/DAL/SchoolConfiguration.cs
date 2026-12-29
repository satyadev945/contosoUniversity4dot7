using System.Data.Entity;
using System.Data.Entity.Infrastructure;
using System.Data.Entity.SqlServer;

namespace ContosoUniversity.DAL
{
    public class SchoolConfiguration : DbConfiguration
    {
        public SchoolConfiguration()
        {
            // Same default as the entityFramework section of Web.config (LocalDB, mssqllocaldb).
            SetDefaultConnectionFactory(new LocalDbConnectionFactory("mssqllocaldb"));
            SetExecutionStrategy("System.Data.SqlClient", () => new SqlAzureExecutionStrategy());

            // Formerly DbInterception.Add(...) in Global.asax Application_Start.
            AddInterceptor(new SchoolInterceptorTransientErrors());
            AddInterceptor(new SchoolInterceptorLogging());
        }
    }
}
