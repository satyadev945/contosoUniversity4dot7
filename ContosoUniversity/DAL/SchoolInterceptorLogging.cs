using System.Data.Common;
using System.Diagnostics;
using ContosoUniversity.Logging;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace ContosoUniversity.DAL
{
    /// <summary>
    /// EF Core command interceptor that logs SQL command execution times and errors.
    /// Uses EF Core 10 DbCommandInterceptor API with CommandExecutedEventData and CommandErrorEventData.
    /// </summary>
    public class SchoolInterceptorLogging : DbCommandInterceptor
    {
        private readonly ISchoolLogger _logger;

        public SchoolInterceptorLogging(ISchoolLogger logger)
        {
            _logger = logger;
        }

        // Log successful reader executions
        public override DbDataReader ReaderExecuted(
            DbCommand command,
            CommandExecutedEventData eventData,
            DbDataReader result)
        {
            _logger.TraceApi("SQL Database", "SchoolInterceptor.ReaderExecuted",
                eventData.Duration, "Command: {0}", command.CommandText);
            return base.ReaderExecuted(command, eventData, result);
        }

        // Log successful scalar executions
        public override object? ScalarExecuted(
            DbCommand command,
            CommandExecutedEventData eventData,
            object? result)
        {
            _logger.TraceApi("SQL Database", "SchoolInterceptor.ScalarExecuted",
                eventData.Duration, "Command: {0}", command.CommandText);
            return base.ScalarExecuted(command, eventData, result);
        }

        // Log successful non-query executions
        public override int NonQueryExecuted(
            DbCommand command,
            CommandExecutedEventData eventData,
            int result)
        {
            _logger.TraceApi("SQL Database", "SchoolInterceptor.NonQueryExecuted",
                eventData.Duration, "Command: {0}", command.CommandText);
            return base.NonQueryExecuted(command, eventData, result);
        }

        // Log command failures (errors)
        public override void CommandFailed(
            DbCommand command,
            CommandErrorEventData eventData)
        {
            _logger.Error(eventData.Exception, "Error executing command: {0}", command.CommandText);
            base.CommandFailed(command, eventData);
        }
    }
}
