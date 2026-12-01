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
            Assert.Equal(default(DateTime), student.EnrollmentDate);
            Assert.NotNull(student.Enrollments);
        }

        [Fact]
        public void Student_SetLastName_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.LastName = "Alexander";

            // Assert
            Assert.Equal("Alexander", student.LastName);
        }

        [Fact]
        public void Student_SetFirstMidName_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.FirstMidName = "Carson";

            // Assert
            Assert.Equal("Carson", student.FirstMidName);
        }

        [Fact]
        public void Student_SetEnrollmentDate_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();
            var date = new DateTime(2023, 9, 1);

            // Act
            student.EnrollmentDate = date;

            // Assert
            Assert.Equal(date, student.EnrollmentDate);
        }

        [Fact]
        public void Student_FullName_ReturnsConcatenatedLastNameAndFirstMidName()
        {
            // Arrange
            var student = new Student
            {
                LastName = "Alexander",
                FirstMidName = "Carson"
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal("Alexander, Carson", fullName);
        }

        [Fact]
        public void Student_FullName_WithEmptyLastName_ReturnsCorrectFormat()
        {
            // Arrange
            var student = new Student
            {
                LastName = "",
                FirstMidName = "Carson"
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal(", Carson", fullName);
        }

        [Fact]
        public void Student_FullName_WithEmptyFirstMidName_ReturnsCorrectFormat()
        {
            // Arrange
            var student = new Student
            {
                LastName = "Alexander",
                FirstMidName = ""
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal("Alexander, ", fullName);
        }

        [Fact]
        public void Student_FullName_WithBothEmpty_ReturnsCommaSpace()
        {
            // Arrange
            var student = new Student
            {
                LastName = "",
                FirstMidName = ""
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal(", ", fullName);
        }

        [Fact]
        public void Student_Enrollments_DefaultIsEmptyList()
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
        public void Student_SetID_ReturnsCorrectValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.ID = 42;

            // Assert
            Assert.Equal(42, student.ID);
        }

        [Fact]
        public void Student_FullName_WithSpecialCharacters_ReturnsCorrectFormat()
        {
            // Arrange
            var student = new Student
            {
                LastName = "O'Brien",
                FirstMidName = "Mary-Jane"
            };

            // Act
            var fullName = student.FullName;

            // Assert
            Assert.Equal("O'Brien, Mary-Jane", fullName);
        }

        [Fact]
        public void Student_EnrollmentDate_CanBeSetToMinValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.EnrollmentDate = DateTime.MinValue;

            // Assert
            Assert.Equal(DateTime.MinValue, student.EnrollmentDate);
        }

        [Fact]
        public void Student_EnrollmentDate_CanBeSetToMaxValue()
        {
            // Arrange
            var student = new Student();

            // Act
            student.EnrollmentDate = DateTime.MaxValue;

            // Assert
            Assert.Equal(DateTime.MaxValue, student.EnrollmentDate);
        }
    }
}
