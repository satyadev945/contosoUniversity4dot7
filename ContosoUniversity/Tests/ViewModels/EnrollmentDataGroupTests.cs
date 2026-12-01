using System;
using System.Collections.Generic;
using ContosoUniversity.Models;
using ContosoUniversity.ViewModels;
using Xunit;

namespace ContosoUniversity.Tests.ViewModels
{
    public class EnrollmentDataGroupTests
    {
        [Fact]
        public void EnrollmentDataGroup_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var group = new EnrollmentDataGroup();

            // Assert
            Assert.Null(group.EnrollmentDate);
            Assert.Equal(0, group.StudentCount);
        }

        [Fact]
        public void EnrollmentDataGroup_SetEnrollmentDate_ReturnsCorrectValue()
        {
            // Arrange
            var group = new EnrollmentDataGroup();
            var date = new DateTime(2023, 9, 1);

            // Act
            group.EnrollmentDate = date;

            // Assert
            Assert.Equal(date, group.EnrollmentDate);
        }

        [Fact]
        public void EnrollmentDataGroup_SetEnrollmentDate_Null_ReturnsNull()
        {
            // Arrange
            var group = new EnrollmentDataGroup { EnrollmentDate = new DateTime(2023, 9, 1) };

            // Act
            group.EnrollmentDate = null;

            // Assert
            Assert.Null(group.EnrollmentDate);
        }

        [Fact]
        public void EnrollmentDataGroup_SetStudentCount_ReturnsCorrectValue()
        {
            // Arrange
            var group = new EnrollmentDataGroup();

            // Act
            group.StudentCount = 25;

            // Assert
            Assert.Equal(25, group.StudentCount);
        }

        [Fact]
        public void EnrollmentDataGroup_SetStudentCount_Zero_ReturnsZero()
        {
            // Arrange
            var group = new EnrollmentDataGroup { StudentCount = 10 };

            // Act
            group.StudentCount = 0;

            // Assert
            Assert.Equal(0, group.StudentCount);
        }

        [Theory]
        [InlineData(1)]
        [InlineData(10)]
        [InlineData(100)]
        [InlineData(1000)]
        public void EnrollmentDataGroup_SetStudentCount_VariousValues_ReturnsCorrectValue(int count)
        {
            // Arrange
            var group = new EnrollmentDataGroup();

            // Act
            group.StudentCount = count;

            // Assert
            Assert.Equal(count, group.StudentCount);
        }

        [Fact]
        public void EnrollmentDataGroup_SetAllProperties_ReturnsCorrectValues()
        {
            // Arrange
            var date = new DateTime(2022, 1, 15);

            // Act
            var group = new EnrollmentDataGroup
            {
                EnrollmentDate = date,
                StudentCount = 42
            };

            // Assert
            Assert.Equal(date, group.EnrollmentDate);
            Assert.Equal(42, group.StudentCount);
        }
    }
}
