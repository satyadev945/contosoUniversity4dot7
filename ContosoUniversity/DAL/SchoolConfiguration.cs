namespace ContosoUniversity.DAL
{
    /// <summary>
    /// EF Core execution strategy configuration is handled in Program.cs via
    /// options.UseSqlServer(..., opts => opts.EnableRetryOnFailure()).
    /// This class is retained as a placeholder for any future EF Core configuration.
    /// Replaces the EF6 DbConfiguration / SqlAzureExecutionStrategy approach.
    /// </summary>
    public static class SchoolConfiguration
    {
        // Retry-on-failure (equivalent to SqlAzureExecutionStrategy) is configured
        // in Program.cs when registering the DbContext:
        //   options.UseSqlServer(connectionString,
        //       sqlOptions => sqlOptions.EnableRetryOnFailure(
        //           maxRetryCount: 5,
        //           maxRetryDelay: TimeSpan.FromSeconds(30),
        //           errorNumbersToAdd: null));
    }
}
