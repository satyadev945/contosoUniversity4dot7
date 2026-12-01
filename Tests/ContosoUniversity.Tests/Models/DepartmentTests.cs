using System;
using System.Collections.Generic;
using ContosoUniversity.Models;
using Xunit;

namespace ContosoUniversity.Tests.Models
{
    public class DepartmentTests
    {
        [Fact]
        public void Department_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var department = new Department();

            // Assert
            Assert.Equal(0, department.DepartmentID);
            Assert.Equal(string.Empty, department.Name);
            Assert.Equal(0m, department.Budget);
            Assert.Equal(default(DateTime), department.StartDate);
            Assert.Null(department.InstructorID);
            Assert.Null(department.Administrator);
            Assert.NotNull(department.Courses);
        }

        [Fact]
        public void Department_SetDepartmentID_ReturnsCorrectValue()
        {
            // Arrange
            var department = new Department();

            // Act
            department.DepartmentID = 10;

            // Assert
            Assert.Equal(10, department.DepartmentID);
        }

        [Fact]
        public void Department_SetName_ReturnsCorrectValue()
        {
            // Arrange
            var department = new Department();

            // Act
            department.Name = "Engineering";

            // Assert
            Assert.Equal("Engineering", department.Name);
        }

        [Fact]
        public void Department_SetBudget_ReturnsCorrectValue()
        {
            // Arrange
            var department = new Department();

            // Act
            department.Budget = 100000.50m;

            // Assert
            Assert.Equal(100000.50m, department.Budget);
        }

        [Fact]
        public void Department_SetStartDate_ReturnsCorrectValue()
        {
            // Arrange
            var department = new Department();
            var date = new DateTime(2000, 1, 1);

            // Act
            department.StartDate = date;

            // Assert
            Assert.Equal(date, department.StartDate);
        }

        [Fact]
        public void Department_SetInstructorID_ReturnsCorrectValue()
        {
            // Arrange
            var department = new Department();

            // Act
            department.InstructorID = 5;

            // Assert
            Assert.Equal(5, department.InstructorID);
        }

        [Fact]
        public void Department_InstructorID_CanBeNull()
        {
            // Arrange
            var department = new Department();

            // Act
            department.InstructorID = null;

            // Assert
            Assert.Null(department.InstructorID);
        }

        [Fact]
        public void Department_Administrator_CanBeSet()
        {
            // Arrange
            var department = new Department();
            var instructor = new Instructor { ID = 1, LastName = "Smith", FirstMidName = "John" };

            // Act
            department.Administrator = instructor;

            // Assert
            Assert.NotNull(department.Administrator);
            Assert.Equal("Smith", department.Administrator.LastName);
        }

        [Fact]
        public void Department_Administrator_CanBeNull()
        {
            // Arrange
            var department = new Department();

            // Act
            department.Administrator = null;

            // Assert
            Assert.Null(department.Administrator);
        }

        [Fact]
        public void Department_Courses_DefaultIsEmptyList()
        {
            // Arrange & Act
            var department = new Department();

            // Assert
            Assert.NotNull(department.Courses);
            Assert.Empty(department.Courses);
        }

        [Fact]
        public void Department_Courses_CanAddCourse()
        {
            // Arrange
            var department = new Department();
            var course = new Course { CourseID = 1050, Title = "Chemistry", Credits = 3 };

            // Act
            department.Courses.Add(course);

            // Assert
            Assert.Single(department.Courses);
        }

        [Fact]
        public void Department_Budget_CanBeZero()
        {
            // Arrange
            var department = new Department();

            // Act
            department.Budget = 0m;

            // Assert
            Assert.Equal(0m, department.Budget);
        }

        [Fact]
        public void Department_Budget_CanBeNegative()
        {
            // Arrange
            var department = new Department();

            // Act
            department.Budget = -500m;

            // Assert
            Assert.Equal(-500m, department.Budget);
        }

        [Fact]
        public void Department_FullInitialization_AllPropertiesSet()
        {
            // Arrange & Act
            var instructor = new Instructor { ID = 1, LastName = "Smith", FirstMidName = "John" };
            var department = new Department
            {
                DepartmentID = 1,
                Name = "Science",
                Budget = 250000m,
                StartDate = new DateTime(2000, 9, 1),
                InstructorID = 1,
                Administrator = instructor
            };

            // Assert
            Assert.Equal(1, department.DepartmentID);
            Assert.Equal("Science", department.Name);
            Assert.Equal(250000m, department.Budget);
            Assert.Equal(new DateTime(2000, 9, 1), department.StartDate);
            Assert.Equal(1, department.InstructorID);
            Assert.NotNull(department.Administrator);
        }
    }
}
