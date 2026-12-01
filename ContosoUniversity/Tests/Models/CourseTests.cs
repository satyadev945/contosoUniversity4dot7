using System;
using System.Collections.Generic;
using ContosoUniversity.Models;
using Xunit;

namespace ContosoUniversity.Tests.Models
{
    public class CourseTests
    {
        [Fact]
        public void Course_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var course = new Course();

            // Assert
            Assert.Equal(0, course.CourseID);
            Assert.Equal(string.Empty, course.Title);
            Assert.Equal(0, course.Credits);
            Assert.Equal(0, course.DepartmentID);
            Assert.NotNull(course.Enrollments);
            Assert.NotNull(course.Instructors);
        }

        [Fact]
        public void Course_SetCourseID_ReturnsCorrectValue()
        {
            // Arrange
            var course = new Course();

            // Act
            course.CourseID = 1050;

            // Assert
            Assert.Equal(1050, course.CourseID);
        }

        [Fact]
        public void Course_SetTitle_ReturnsCorrectValue()
        {
            // Arrange
            var course = new Course();

            // Act
            course.Title = "Introduction to Chemistry";

            // Assert
            Assert.Equal("Introduction to Chemistry", course.Title);
        }

        [Fact]
        public void Course_SetCredits_ReturnsCorrectValue()
        {
            // Arrange
            var course = new Course();

            // Act
            course.Credits = 3;

            // Assert
            Assert.Equal(3, course.Credits);
        }

        [Fact]
        public void Course_SetDepartmentID_ReturnsCorrectValue()
        {
            // Arrange
            var course = new Course();

            // Act
            course.DepartmentID = 2;

            // Assert
            Assert.Equal(2, course.DepartmentID);
        }

        [Fact]
        public void Course_SetDepartment_ReturnsCorrectValue()
        {
            // Arrange
            var course = new Course();
            var department = new Department { DepartmentID = 1, Name = "Science" };

            // Act
            course.Department = department;

            // Assert
            Assert.NotNull(course.Department);
            Assert.Equal("Science", course.Department.Name);
        }

        [Fact]
        public void Course_Enrollments_DefaultsToEmptyList()
        {
            // Arrange & Act
            var course = new Course();

            // Assert
            Assert.NotNull(course.Enrollments);
            Assert.Empty(course.Enrollments);
        }

        [Fact]
        public void Course_Instructors_DefaultsToEmptyList()
        {
            // Arrange & Act
            var course = new Course();

            // Assert
            Assert.NotNull(course.Instructors);
            Assert.Empty(course.Instructors);
        }

        [Fact]
        public void Course_Enrollments_CanAddEnrollment()
        {
            // Arrange
            var course = new Course();
            var enrollment = new Enrollment { EnrollmentID = 1, CourseID = 1050, StudentID = 1 };

            // Act
            course.Enrollments.Add(enrollment);

            // Assert
            Assert.Single(course.Enrollments);
        }

        [Fact]
        public void Course_Instructors_CanAddInstructor()
        {
            // Arrange
            var course = new Course();
            var instructor = new Instructor { ID = 1, LastName = "Smith", FirstMidName = "John" };

            // Act
            course.Instructors.Add(instructor);

            // Assert
            Assert.Single(course.Instructors);
        }

        [Theory]
        [InlineData(0)]
        [InlineData(1)]
        [InlineData(3)]
        [InlineData(5)]
        public void Course_SetCredits_ValidRange_ReturnsCorrectValue(int credits)
        {
            // Arrange
            var course = new Course();

            // Act
            course.Credits = credits;

            // Assert
            Assert.Equal(credits, course.Credits);
        }
    }
}
