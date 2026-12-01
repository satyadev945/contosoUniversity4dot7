using System.Data.Common;
using System.Diagnostics;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Logging;

namespace ContosoUniversity.DAL
{
    /// <summary>
    /// EF Core command interceptor for logging SQL commands.
    /// Replaces the EF6 SchoolInterceptorLogging (DbCommandInterceptor).
    /// </summary>
    public class SchoolInterceptorLogging : DbCommandInterceptor
    {
        private readonly ILogger<SchoolInterceptorLogging> _logger;
        private readonly Stopwatch _stopwatch = new Stopwatch();

        public SchoolInterceptorLogging(ILogger<SchoolInterceptorLogging> logger)
        {
            _logger = logger;
        }

        public override InterceptionResult<DbDataReader> ReaderExecuting(
            DbCommand command,
            CommandEventData eventData,
            InterceptionResult<DbDataReader> result)
        {
            _stopwatch.Restart();
            return base.ReaderExecuting(command, eventData, result);
        }

        public override DbDataReader ReaderExecuted(
            DbCommand command,
            CommandExecutedEventData eventData,
            DbDataReader result)
        {
            _stopwatch.Stop();
            _logger.LogInformation("SQL Database; SchoolInterceptor.ReaderExecuted; Elapsed: {Elapsed}; Command: {CommandText}",
                _stopwatch.Elapsed, command.CommandText);
            return base.ReaderExecuted(command, eventData, result);
        }

        public override void CommandFailed(
            DbCommand command,
            CommandErrorEventData eventData)
        {
            _logger.LogError(eventData.Exception, "Error executing command: {CommandText}", command.CommandText);
            base.CommandFailed(command, eventData);
        }

        public override InterceptionResult<object> ScalarExecuting(
            DbCommand command,
            CommandEventData eventData,
            InterceptionResult<object> result)
        {
            _stopwatch.Restart();
            return base.ScalarExecuting(command, eventData, result);
        }

        public override object? ScalarExecuted(
            DbCommand command,
            CommandExecutedEventData eventData,
            object? result)
        {
            _stopwatch.Stop();
            _logger.LogInformation("SQL Database; SchoolInterceptor.ScalarExecuted; Elapsed: {Elapsed}; Command: {CommandText}",
                _stopwatch.Elapsed, command.CommandText);
            return base.ScalarExecuted(command, eventData, result);
        }

        public override InterceptionResult<int> NonQueryExecuting(
            DbCommand command,
            CommandEventData eventData,
            InterceptionResult<int> result)
        {
            _stopwatch.Restart();
            return base.NonQueryExecuting(command, eventData, result);
        }

        public override int NonQueryExecuted(
            DbCommand command,
            CommandExecutedEventData eventData,
            int result)
        {
            _stopwatch.Stop();
            _logger.LogInformation("SQL Database; SchoolInterceptor.NonQueryExecuted; Elapsed: {Elapsed}; Command: {CommandText}",
                _stopwatch.Elapsed, command.CommandText);
            return base.NonQueryExecuted(command, eventData, result);
        }
    }
}
