using System.Data.Common;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Logging;

namespace ContosoUniversity.DAL
{
    /// <summary>
    /// EF Core command interceptor for simulating transient errors (for testing purposes).
    /// Replaces the EF6 SchoolInterceptorTransientErrors (DbCommandInterceptor).
    /// </summary>
    public class SchoolInterceptorTransientErrors : DbCommandInterceptor
    {
        private int _counter = 0;
        private readonly ILogger<SchoolInterceptorTransientErrors> _logger;

        public SchoolInterceptorTransientErrors(ILogger<SchoolInterceptorTransientErrors> logger)
        {
            _logger = logger;
        }

        public override InterceptionResult<DbDataReader> ReaderExecuting(
            DbCommand command,
            CommandEventData eventData,
            InterceptionResult<DbDataReader> result)
        {
            bool throwTransientErrors = false;
            if (command.Parameters.Count > 0 && command.Parameters[0].Value?.ToString() == "%Throw%")
            {
                throwTransientErrors = true;
                command.Parameters[0].Value = "%an%";
                if (command.Parameters.Count > 1)
                {
                    command.Parameters[1].Value = "%an%";
                }
            }

            if (throwTransientErrors && _counter < 4)
            {
                _logger.LogInformation("Returning transient error for command: {CommandText}", command.CommandText);
                _counter++;
                // Throw a transient exception to simulate SQL transient errors
                throw new InvalidOperationException("Simulated transient SQL error for testing purposes.");
            }

            return base.ReaderExecuting(command, eventData, result);
        }
    }
}
