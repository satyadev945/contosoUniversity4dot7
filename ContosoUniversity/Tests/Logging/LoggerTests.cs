using System;
using System.Collections.Generic;
using System.Diagnostics;
using ContosoUniversity.Logging;
using Xunit;

namespace ContosoUniversity.Tests.Logging
{
    public class LoggerTests
    {
        private readonly Logger _logger;

        public LoggerTests()
        {
            _logger = new Logger();
        }

        [Fact]
        public void Logger_Constructor_CreatesInstance()
        {
            // Arrange & Act
            var logger = new Logger();

            // Assert
            Assert.NotNull(logger);
        }

        [Fact]
        public void Logger_ImplementsISchoolLogger()
        {
            // Arrange & Act
            var logger = new Logger();

            // Assert
            Assert.IsAssignableFrom<ISchoolLogger>(logger);
        }

        [Fact]
        public void Logger_Information_WithMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Information("Test message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Information_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Information("Test {0}", "message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Information_WithException_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var ex = new Exception("Test exception");

            // Act & Assert
            var exception = Record.Exception(() => logger.Information(ex, "Error: {0}", "details"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Warning_WithMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Warning("Warning message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Warning_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Warning("Warning {0}", "message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Warning_WithException_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var ex = new Exception("Warning exception");

            // Act & Assert
            var exception = Record.Exception(() => logger.Warning(ex, "Warning: {0}", "details"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Error("Error message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Error("Error {0}", "message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithException_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var ex = new Exception("Error exception");

            // Act & Assert
            var exception = Record.Exception(() => logger.Error(ex, "Error: {0}", "details"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithThreeParams_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.FromMilliseconds(100);

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("SQL Database", "TestMethod", timespan));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithProperties_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.FromMilliseconds(200);

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("SQL Database", "TestMethod", timespan, "key=value"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.FromMilliseconds(300);

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("SQL Database", "TestMethod", timespan, "Command: {0}", "SELECT * FROM Students"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Information_WithEmptyMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Information(string.Empty));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithNullExceptionMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var ex = new Exception();

            // Act & Assert
            var exception = Record.Exception(() => logger.Error(ex, "Error occurred: {0}", "no details"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithZeroTimespan_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.Zero;

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("Component", "Method", timespan));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithLargeTimespan_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.FromHours(1);

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("Component", "Method", timespan, "properties"));
            Assert.Null(exception);
        }
    }
}
