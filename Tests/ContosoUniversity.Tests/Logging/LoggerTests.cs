using System;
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
        public void Logger_ImplementsILogger()
        {
            // Arrange & Act
            var logger = new Logger();

            // Assert
            Assert.IsAssignableFrom<ILogger>(logger);
        }

        [Fact]
        public void Logger_Information_WithMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Information("Test information message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Information_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Information("Test {0} message", "formatted"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Information_WithException_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var ex = new Exception("Test exception");

            // Act & Assert
            var exception = Record.Exception(() => logger.Information(ex, "Error: {0}", "test"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Warning_WithMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Warning("Test warning message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Warning_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Warning("Test {0} warning", "formatted"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Warning_WithException_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var ex = new Exception("Test warning exception");

            // Act & Assert
            var exception = Record.Exception(() => logger.Warning(ex, "Warning: {0}", "test"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Error("Test error message"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Error("Test {0} error", "formatted"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithException_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var ex = new Exception("Test error exception");

            // Act & Assert
            var exception = Record.Exception(() => logger.Error(ex, "Error: {0}", "test"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithThreeParams_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.FromMilliseconds(100);

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("Database", "Query", timespan));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithProperties_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.FromMilliseconds(200);

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("Database", "Query", timespan, "key=value"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_TraceApi_WithFormat_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var timespan = TimeSpan.FromMilliseconds(150);

            // Act & Assert
            var exception = Record.Exception(() => logger.TraceApi("Database", "Query", timespan, "key={0}", "value"));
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
        public void Logger_Warning_WithEmptyMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Warning(string.Empty));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithEmptyMessage_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Error(string.Empty));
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
        public void Logger_Information_WithMultipleFormatArgs_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();

            // Act & Assert
            var exception = Record.Exception(() => logger.Information("Test {0} {1} {2}", "arg1", "arg2", "arg3"));
            Assert.Null(exception);
        }

        [Fact]
        public void Logger_Error_WithNestedException_DoesNotThrow()
        {
            // Arrange
            var logger = new Logger();
            var innerEx = new InvalidOperationException("Inner exception");
            var outerEx = new Exception("Outer exception", innerEx);

            // Act & Assert
            var exception = Record.Exception(() => logger.Error(outerEx, "Nested error: {0}", "test"));
            Assert.Null(exception);
        }
    }
}
