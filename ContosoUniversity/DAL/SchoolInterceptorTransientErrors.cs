using System;
using System.Data.Common;
using System.Data.Entity;
using System.Data.Entity.Infrastructure.Interception;
using Npgsql;
using System.Diagnostics;
using System.Reflection;
using System.Linq;
using ContosoUniversity.Logging;


//dummy test class for generating errors for database logger
namespace ContosoUniversity.DAL
{
    public class SchoolInterceptorTransientErrors : DbCommandInterceptor
    {
        private int _counter = 0;
        private ILogger _logger = new Logger();

        public override void ReaderExecuting(DbCommand command, DbCommandInterceptionContext<DbDataReader> interceptionContext)
        {
            bool throwTransientErrors = false;
            if (command.Parameters.Count > 0 && command.Parameters[0].Value.ToString() == "%Throw%")
            {
                throwTransientErrors = true;
                command.Parameters[0].Value = "%an%";
                command.Parameters[1].Value = "%an%";
            }

            if (throwTransientErrors && _counter < 4)
            {
                _logger.Information("Returning transient error for command: {0}", command.CommandText);
                _counter++;
                interceptionContext.Exception = CreateDummyPostgresException();
            }
        }

        private PostgresException CreateDummyPostgresException()
        {
            // PostgreSQL delivers exactly one error per exception (57P03 = cannot_connect_now)
            var postgresException = new PostgresException("Dummy", "ERROR", "ERROR", "57P03");

            return postgresException;
        }
    }
}