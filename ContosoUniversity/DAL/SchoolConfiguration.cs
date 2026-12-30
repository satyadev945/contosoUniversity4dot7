using System.Data.Entity;
using System.Data.Entity.SqlServer;
using System.Data.SqlClient;

namespace ContosoUniversity.DAL
{
    /// <summary>
    /// Code-based EF6 configuration. EF6 on .NET does not read the entityFramework section of web.config,
    /// so the provider, the execution strategy and the interceptors are registered here.
    /// </summary>
    public class SchoolConfiguration : DbConfiguration
    {
        public SchoolConfiguration()
        {
            SetProviderFactory("System.Data.SqlClient", SqlClientFactory.Instance);
            SetProviderServices("System.Data.SqlClient", SqlProviderServices.Instance);
            SetExecutionStrategy("System.Data.SqlClient", () => new SqlAzureExecutionStrategy());

            // Previously registered with DbInterception.Add in Global.asax Application_Start.
            AddInterceptor(new SchoolInterceptorTransientErrors());
            AddInterceptor(new SchoolInterceptorLogging());
        }
    }
}
