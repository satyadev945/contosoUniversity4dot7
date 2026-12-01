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
            group.StudentCount = 42;

            // Assert
            Assert.Equal(42, group.StudentCount);
        }

        [Fact]
        public void EnrollmentDataGroup_SetStudentCount_Zero_ReturnsZero()
        {
            // Arrange
            var group = new EnrollmentDataGroup();

            // Act
            group.StudentCount = 0;

            // Assert
            Assert.Equal(0, group.StudentCount);
        }

        [Fact]
        public void EnrollmentDataGroup_SetStudentCount_LargeValue_ReturnsCorrectValue()
        {
            // Arrange
            var group = new EnrollmentDataGroup();

            // Act
            group.StudentCount = 10000;

            // Assert
            Assert.Equal(10000, group.StudentCount);
        }

        [Fact]
        public void EnrollmentDataGroup_FullInitialization_AllPropertiesSet()
        {
            // Arrange & Act
            var group = new EnrollmentDataGroup
            {
                EnrollmentDate = new DateTime(2022, 9, 1),
                StudentCount = 15
            };

            // Assert
            Assert.Equal(new DateTime(2022, 9, 1), group.EnrollmentDate);
            Assert.Equal(15, group.StudentCount);
        }
    }
}
