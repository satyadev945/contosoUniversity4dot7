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
            course.Title = "Chemistry";

            // Assert
            Assert.Equal("Chemistry", course.Title);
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
            course.DepartmentID = 5;

            // Assert
            Assert.Equal(5, course.DepartmentID);
        }

        [Fact]
        public void Course_Enrollments_DefaultIsEmptyList()
        {
            // Arrange & Act
            var course = new Course();

            // Assert
            Assert.NotNull(course.Enrollments);
            Assert.Empty(course.Enrollments);
        }

        [Fact]
        public void Course_Instructors_DefaultIsEmptyList()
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

        [Fact]
        public void Course_Credits_CanBeZero()
        {
            // Arrange
            var course = new Course();

            // Act
            course.Credits = 0;

            // Assert
            Assert.Equal(0, course.Credits);
        }

        [Fact]
        public void Course_Credits_CanBeMaxValue()
        {
            // Arrange
            var course = new Course();

            // Act
            course.Credits = 5;

            // Assert
            Assert.Equal(5, course.Credits);
        }

        [Fact]
        public void Course_FullInitialization_AllPropertiesSet()
        {
            // Arrange & Act
            var department = new Department { DepartmentID = 1, Name = "Science" };
            var course = new Course
            {
                CourseID = 1050,
                Title = "Chemistry",
                Credits = 3,
                DepartmentID = 1,
                Department = department
            };

            // Assert
            Assert.Equal(1050, course.CourseID);
            Assert.Equal("Chemistry", course.Title);
            Assert.Equal(3, course.Credits);
            Assert.Equal(1, course.DepartmentID);
            Assert.NotNull(course.Department);
            Assert.Equal("Science", course.Department.Name);
        }
    }
}
