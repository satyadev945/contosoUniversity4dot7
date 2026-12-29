using System;
using System.Data.Common;
using System.Data.Entity;
using System.Data.Entity.Infrastructure.Interception;
using System.Data.Entity.SqlServer;
using System.Data.SqlClient;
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
                interceptionContext.Exception = CreateDummySqlException();
            }
        }

        private SqlException CreateDummySqlException()
        {
            // The instance of SQL Server you attempted to connect to does not support encryption
            var sqlErrorNumber = 20;

            // The internal constructor of SqlError differs between SQL client versions: take the one
            // that starts with (int, byte, byte, string, string, string, int) and fill the rest with defaults.
            var sqlErrorCtor = typeof(SqlError).GetConstructors(BindingFlags.Instance | BindingFlags.NonPublic)
                .Where(c => c.GetParameters().Length >= 7
                    && c.GetParameters()[0].ParameterType == typeof(int)
                    && c.GetParameters()[1].ParameterType == typeof(byte)
                    && c.GetParameters()[2].ParameterType == typeof(byte)
                    && c.GetParameters()[6].ParameterType == typeof(int))
                .OrderBy(c => c.GetParameters().Length)
                .First();
            var sqlErrorArgs = sqlErrorCtor.GetParameters()
                .Select(p => p.ParameterType.IsValueType ? Activator.CreateInstance(p.ParameterType) : null)
                .ToArray();
            sqlErrorArgs[0] = sqlErrorNumber;
            sqlErrorArgs[1] = (byte)0;
            sqlErrorArgs[2] = (byte)0;
            sqlErrorArgs[3] = "";
            sqlErrorArgs[4] = "";
            sqlErrorArgs[5] = "";
            sqlErrorArgs[6] = 1;
            var sqlError = sqlErrorCtor.Invoke(sqlErrorArgs);

            var errorCollection = Activator.CreateInstance(typeof(SqlErrorCollection), true);
            var addMethod = typeof(SqlErrorCollection).GetMethod("Add", BindingFlags.Instance | BindingFlags.NonPublic);
            addMethod.Invoke(errorCollection, new[] { sqlError });

            var sqlExceptionCtor = typeof(SqlException).GetConstructors(BindingFlags.Instance | BindingFlags.NonPublic)
                .Where(c => c.GetParameters().Length == 4
                    && c.GetParameters()[1].ParameterType == typeof(SqlErrorCollection)
                    && c.GetParameters()[3].ParameterType == typeof(Guid))
                .First();
            var sqlException = (SqlException)sqlExceptionCtor.Invoke(new object[] { "Dummy", errorCollection, null, Guid.NewGuid() });

            return sqlException;
        }
    }
}