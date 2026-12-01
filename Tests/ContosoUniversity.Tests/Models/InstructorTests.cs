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
            Assert.Equal(default(DateTime), instructor.HireDate);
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
        public void Instructor_SetHireDate_ReturnsCorrectValue()
        {
            // Arrange
            var instructor = new Instructor();
            var date = new DateTime(2010, 1, 15);

            // Act
            instructor.HireDate = date;

            // Assert
            Assert.Equal(date, instructor.HireDate);
        }

        [Fact]
        public void Instructor_FullName_ReturnsConcatenatedLastNameAndFirstMidName()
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
        public void Instructor_FullName_WithEmptyLastName_ReturnsCorrectFormat()
        {
            // Arrange
            var instructor = new Instructor
            {
                LastName = "",
                FirstMidName = "John"
            };

            // Act
            var fullName = instructor.FullName;

            // Assert
            Assert.Equal(", John", fullName);
        }

        [Fact]
        public void Instructor_FullName_WithEmptyFirstMidName_ReturnsCorrectFormat()
        {
            // Arrange
            var instructor = new Instructor
            {
                LastName = "Smith",
                FirstMidName = ""
            };

            // Act
            var fullName = instructor.FullName;

            // Assert
            Assert.Equal("Smith, ", fullName);
        }

        [Fact]
        public void Instructor_Courses_DefaultIsEmptyList()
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
            var course = new Course { CourseID = 1050, Title = "Chemistry", Credits = 3 };

            // Act
            instructor.Courses.Add(course);

            // Assert
            Assert.Single(instructor.Courses);
        }

        [Fact]
        public void Instructor_OfficeAssignment_CanBeSet()
        {
            // Arrange
            var instructor = new Instructor { ID = 1 };
            var officeAssignment = new OfficeAssignment { InstructorID = 1, Location = "Room 101" };

            // Act
            instructor.OfficeAssignment = officeAssignment;

            // Assert
            Assert.NotNull(instructor.OfficeAssignment);
            Assert.Equal("Room 101", instructor.OfficeAssignment.Location);
        }

        [Fact]
        public void Instructor_OfficeAssignment_CanBeNull()
        {
            // Arrange
            var instructor = new Instructor();

            // Act
            instructor.OfficeAssignment = null;

            // Assert
            Assert.Null(instructor.OfficeAssignment);
        }

        [Fact]
        public void Instructor_SetID_ReturnsCorrectValue()
        {
            // Arrange
            var instructor = new Instructor();

            // Act
            instructor.ID = 99;

            // Assert
            Assert.Equal(99, instructor.ID);
        }

        [Fact]
        public void Instructor_HireDate_CanBeSetToMinValue()
        {
            // Arrange
            var instructor = new Instructor();

            // Act
            instructor.HireDate = DateTime.MinValue;

            // Assert
            Assert.Equal(DateTime.MinValue, instructor.HireDate);
        }

        [Fact]
        public void Instructor_FullName_WithSpecialCharacters_ReturnsCorrectFormat()
        {
            // Arrange
            var instructor = new Instructor
            {
                LastName = "Van Der Berg",
                FirstMidName = "Anne-Marie"
            };

            // Act
            var fullName = instructor.FullName;

            // Assert
            Assert.Equal("Van Der Berg, Anne-Marie", fullName);
        }
    }
}
