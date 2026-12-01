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
            Assert.NotNull(data.Courses);
            Assert.NotNull(data.Enrollments);
            Assert.Empty(data.Instructors);
            Assert.Empty(data.Courses);
            Assert.Empty(data.Enrollments);
        }

        [Fact]
        public void InstructorIndexData_SetInstructors_ReturnsCorrectValue()
        {
            // Arrange
            var data = new InstructorIndexData();
            var instructors = new List<Instructor>
            {
                new Instructor { ID = 1, LastName = "Smith", FirstMidName = "John" },
                new Instructor { ID = 2, LastName = "Doe", FirstMidName = "Jane" }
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
                new Course { CourseID = 1050, Title = "Chemistry" },
                new Course { CourseID = 2050, Title = "Literature" }
            };

            // Act
            data.Courses = courses;

            // Assert
            Assert.Equal(2, data.Courses.Count());
        }

        [Fact]
        public void InstructorIndexData_SetEnrollments_ReturnsCorrectValue()
        {
            // Arrange
            var data = new InstructorIndexData();
            var enrollments = new List<Enrollment>
            {
                new Enrollment { EnrollmentID = 1, CourseID = 1050, StudentID = 1 },
                new Enrollment { EnrollmentID = 2, CourseID = 2050, StudentID = 2 }
            };

            // Act
            data.Enrollments = enrollments;

            // Assert
            Assert.Equal(2, data.Enrollments.Count());
        }

        [Fact]
        public void InstructorIndexData_Instructors_CanBeEmptyList()
        {
            // Arrange
            var data = new InstructorIndexData();

            // Act
            data.Instructors = new List<Instructor>();

            // Assert
            Assert.Empty(data.Instructors);
        }

        [Fact]
        public void InstructorIndexData_Courses_CanBeEmptyList()
        {
            // Arrange
            var data = new InstructorIndexData();

            // Act
            data.Courses = new List<Course>();

            // Assert
            Assert.Empty(data.Courses);
        }

        [Fact]
        public void InstructorIndexData_Enrollments_CanBeEmptyList()
        {
            // Arrange
            var data = new InstructorIndexData();

            // Act
            data.Enrollments = new List<Enrollment>();

            // Assert
            Assert.Empty(data.Enrollments);
        }

        [Fact]
        public void InstructorIndexData_SetAllProperties_ReturnsCorrectValues()
        {
            // Arrange
            var instructors = new List<Instructor> { new Instructor { ID = 1 } };
            var courses = new List<Course> { new Course { CourseID = 1050 } };
            var enrollments = new List<Enrollment> { new Enrollment { EnrollmentID = 1 } };

            // Act
            var data = new InstructorIndexData
            {
                Instructors = instructors,
                Courses = courses,
                Enrollments = enrollments
            };

            // Assert
            Assert.Single(data.Instructors);
            Assert.Single(data.Courses);
            Assert.Single(data.Enrollments);
        }
    }
}
