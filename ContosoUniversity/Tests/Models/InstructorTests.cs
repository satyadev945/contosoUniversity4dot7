using System;
using System.Collections.Generic;
using ContosoUniversity.Models;
using Xunit;

namespace ContosoUniversity.Tests.Models
{
    public class InstructorTests
    {
        [Fact]
        public void Instructor_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var instructor = new Instructor();

            // Assert
            Assert.Equal(0, instructor.ID);
            Assert.Equal(string.Empty, instructor.LastName);
            Assert.Equal(string.Empty, instructor.FirstMidName);
            Assert.NotNull(instructor.Courses);
            Assert.Null(instructor.OfficeAssignment);
        }

        [Fact]
        public void Instructor_SetLastName_ReturnsCorrectValue()
        {
            // Arrange
            var instructor = new Instructor();

            // Act
            instructor.LastName = "Smith";

            // Assert
            Assert.Equal("Smith", instructor.LastName);
        }

        [Fact]
        public void Instructor_SetFirstMidName_ReturnsCorrectValue()
        {
            // Arrange
            var instructor = new Instructor();

            // Act
            instructor.FirstMidName = "John";

            // Assert
            Assert.Equal("John", instructor.FirstMidName);
        }

        [Fact]
        public void Instructor_FullName_CombinesLastNameAndFirstMidName()
        {
            // Arrange
            var instructor = new Instructor
            {
                LastName = "Smith",
                FirstMidName = "John"
            };

            // Act
            var fullName = instructor.FullName;

            // Assert
            Assert.Equal("Smith, John", fullName);
        }

        [Fact]
        public void Instructor_FullName_WithEmptyNames_ReturnsCommaWithSpaces()
        {
            // Arrange
            var instructor = new Instructor
            {
                LastName = string.Empty,
                FirstMidName = string.Empty
            };

            // Act
            var fullName = instructor.FullName;

            // Assert
            Assert.Equal(", ", fullName);
        }

        [Fact]
        public void Instructor_SetHireDate_ReturnsCorrectValue()
        {
            // Arrange
            var instructor = new Instructor();
            var hireDate = new DateTime(2020, 1, 15);

            // Act
            instructor.HireDate = hireDate;

            // Assert
            Assert.Equal(hireDate, instructor.HireDate);
        }

        [Fact]
        public void Instructor_SetID_ReturnsCorrectValue()
        {
            // Arrange
            var instructor = new Instructor();

            // Act
            instructor.ID = 42;

            // Assert
            Assert.Equal(42, instructor.ID);
        }

        [Fact]
        public void Instructor_Courses_DefaultsToEmptyList()
        {
            // Arrange & Act
            var instructor = new Instructor();

            // Assert
            Assert.NotNull(instructor.Courses);
            Assert.Empty(instructor.Courses);
        }

        [Fact]
        public void Instructor_Courses_CanAddCourse()
        {
            // Arrange
            var instructor = new Instructor();
            var course = new Course { CourseID = 1, Title = "Math" };

            // Act
            instructor.Courses.Add(course);

            // Assert
            Assert.Single(instructor.Courses);
        }

        [Fact]
        public void Instructor_OfficeAssignment_CanBeSet()
        {
            // Arrange
            var instructor = new Instructor();
            var officeAssignment = new OfficeAssignment { Location = "Room 101" };

            // Act
            instructor.OfficeAssignment = officeAssignment;

            // Assert
            Assert.NotNull(instructor.OfficeAssignment);
            Assert.Equal("Room 101", instructor.OfficeAssignment.Location);
        }

        [Fact]
        public void Instructor_FullName_WithSpecialCharacters_ReturnsCorrectValue()
        {
            // Arrange
            var instructor = new Instructor
            {
                LastName = "O'Brien",
                FirstMidName = "Mary-Jane"
            };

            // Act
            var fullName = instructor.FullName;

            // Assert
            Assert.Equal("O'Brien, Mary-Jane", fullName);
        }
    }
}
