using System.Collections.Generic;
using ContosoUniversity.Models;
using ContosoUniversity.ViewModels;
using Xunit;

namespace ContosoUniversity.Tests.ViewModels
{
    public class InstructorIndexDataTests
    {
        [Fact]
        public void InstructorIndexData_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var data = new InstructorIndexData();

            // Assert
            Assert.NotNull(data.Instructors);
            Assert.Empty(data.Instructors);
            Assert.Null(data.Courses);
            Assert.Null(data.Enrollments);
        }

        [Fact]
        public void InstructorIndexData_SetInstructors_ReturnsCorrectValue()
        {
            // Arrange
            var data = new InstructorIndexData();
            var instructors = new List<Instructor>
            {
                new Instructor { ID = 1, LastName = "Smith", FirstMidName = "John" },
                new Instructor { ID = 2, LastName = "Jones", FirstMidName = "Alice" }
            };

            // Act
            data.Instructors = instructors;

            // Assert
            Assert.Equal(2, data.Instructors.Count());
        }

        [Fact]
        public void InstructorIndexData_SetCourses_ReturnsCorrectValue()
        {
            // Arrange
            var data = new InstructorIndexData();
            var courses = new List<Course>
            {
                new Course { CourseID = 1050, Title = "Chemistry", Credits = 3 },
                new Course { CourseID = 4022, Title = "Microeconomics", Credits = 3 }
            };

            // Act
            data.Courses = courses;

            // Assert
            Assert.NotNull(data.Courses);
            Assert.Equal(2, data.Courses.Count());
        }

        [Fact]
        public void InstructorIndexData_SetCourses_Null_ReturnsNull()
        {
            // Arrange
            var data = new InstructorIndexData();
            data.Courses = new List<Course>();

            // Act
            data.Courses = null;

            // Assert
            Assert.Null(data.Courses);
        }

        [Fact]
        public void InstructorIndexData_SetEnrollments_ReturnsCorrectValue()
        {
            // Arrange
            var data = new InstructorIndexData();
            var enrollments = new List<Enrollment>
            {
                new Enrollment { EnrollmentID = 1, CourseID = 1050, StudentID = 1, Grade = Grade.A },
                new Enrollment { EnrollmentID = 2, CourseID = 1050, StudentID = 2, Grade = Grade.B }
            };

            // Act
            data.Enrollments = enrollments;

            // Assert
            Assert.NotNull(data.Enrollments);
            Assert.Equal(2, data.Enrollments.Count());
        }

        [Fact]
        public void InstructorIndexData_SetEnrollments_Null_ReturnsNull()
        {
            // Arrange
            var data = new InstructorIndexData();
            data.Enrollments = new List<Enrollment>();

            // Act
            data.Enrollments = null;

            // Assert
            Assert.Null(data.Enrollments);
        }

        [Fact]
        public void InstructorIndexData_Instructors_CanBeEmptyList()
        {
            // Arrange
            var data = new InstructorIndexData();

            // Act
            data.Instructors = new List<Instructor>();

            // Assert
            Assert.NotNull(data.Instructors);
            Assert.Empty(data.Instructors);
        }

        [Fact]
        public void InstructorIndexData_FullInitialization_AllPropertiesSet()
        {
            // Arrange
            var instructors = new List<Instructor> { new Instructor { ID = 1, LastName = "Smith", FirstMidName = "John" } };
            var courses = new List<Course> { new Course { CourseID = 1050, Title = "Chemistry", Credits = 3 } };
            var enrollments = new List<Enrollment> { new Enrollment { EnrollmentID = 1, CourseID = 1050, StudentID = 1 } };

            // Act
            var data = new InstructorIndexData
            {
                Instructors = instructors,
                Courses = courses,
                Enrollments = enrollments
            };

            // Assert
            Assert.Single(data.Instructors);
            Assert.NotNull(data.Courses);
            Assert.Single(data.Courses);
            Assert.NotNull(data.Enrollments);
            Assert.Single(data.Enrollments);
        }
    }
}
