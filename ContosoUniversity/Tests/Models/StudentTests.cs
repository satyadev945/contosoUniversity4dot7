using System;
using System.Collections.Generic;
using ContosoUniversity.Models;
using Xunit;

namespace ContosoUniversity.Tests.Models
{
    public class StudentTests
    {
        [Fact]
        public void Student_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var student = new Student();

            // Assert
            Assert.Equal(0, student.ID);
            Assert.Equal(string.Empty, student.LastName);
            Assert.Equal(string.Empty, student.FirstMidName);
            Assert.NotNull(student.Enrollments);
            Assert.Empty(student.Enrollments);
        }

        [Fact]
        public void Student_SetID_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.ID = 99;

            // Assert
            Assert.Equal(99, student.ID);
        }

        [Fact]
        public void Student_SetLastName_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.LastName = "Johnson";

            // Assert
            Assert.Equal("Johnson", student.LastName);
        }

        [Fact]
        public void Student_SetFirstMidName_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.FirstMidName = "Alice";

            // Assert
            Assert.Equal("Alice", student.FirstMidName);
        }

        [Fact]
        public void Student_FullName_CombinesLastNameAndFirstMidName()
        {
            // Arrange
            var student = new Student
            {
                LastName = "Johnson",
                FirstMidName = "Alice"
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal("Johnson, Alice", fullName);
        }

        [Fact]
        public void Student_FullName_WithEmptyNames_ReturnsCommaWithSpaces()
        {
            // Arrange
            var student = new Student
            {
                LastName = string.Empty,
                FirstMidName = string.Empty
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal(", ", fullName);
        }

        [Fact]
        public void Student_SetEnrollmentDate_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();
            var enrollmentDate = new DateTime(2023, 9, 1);

            // Act
            student.EnrollmentDate = enrollmentDate;

            // Assert
            Assert.Equal(enrollmentDate, student.EnrollmentDate);
        }

        [Fact]
        public void Student_Enrollments_DefaultsToEmptyList()
        {
            // Arrange & Act
            var student = new Student();

            // Assert
            Assert.NotNull(student.Enrollments);
            Assert.Empty(student.Enrollments);
        }

        [Fact]
        public void Student_Enrollments_CanAddEnrollment()
        {
            // Arrange
            var student = new Student();
            var enrollment = new Enrollment { EnrollmentID = 1, CourseID = 1050, StudentID = 1 };

            // Act
            student.Enrollments.Add(enrollment);

            // Assert
            Assert.Single(student.Enrollments);
        }

        [Fact]
        public void Student_Enrollments_CanAddMultipleEnrollments()
        {
            // Arrange
            var student = new Student();
            var enrollment1 = new Enrollment { EnrollmentID = 1, CourseID = 1050, StudentID = 1 };
            var enrollment2 = new Enrollment { EnrollmentID = 2, CourseID = 2050, StudentID = 1 };

            // Act
            student.Enrollments.Add(enrollment1);
            student.Enrollments.Add(enrollment2);

            // Assert
            Assert.Equal(2, student.Enrollments.Count);
        }

        [Fact]
        public void Student_FullName_WithSpecialCharacters_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student
            {
                LastName = "García",
                FirstMidName = "José"
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal("García, José", fullName);
        }
    }
}
