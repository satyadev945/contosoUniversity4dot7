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
            department.Name = "Computer Science";

            // Assert
            Assert.Equal("Computer Science", department.Name);
        }

        [Fact]
        public void Department_SetBudget_ReturnsCorrectValue()
        {
            // Arrange
            var department = new Department();

            // Act
            department.Budget = 50000.00m;

            // Assert
            Assert.Equal(50000.00m, department.Budget);
        }

        [Fact]
        public void Department_SetStartDate_ReturnsCorrectValue()
        {
            // Arrange
            var department = new Department();
            var startDate = new DateTime(2000, 9, 1);

            // Act
            department.StartDate = startDate;

            // Assert
            Assert.Equal(startDate, department.StartDate);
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
            var department = new Department { InstructorID = 5 };

            // Act
            department.InstructorID = null;

            // Assert
            Assert.Null(department.InstructorID);
        }

        [Fact]
        public void Department_SetAdministrator_ReturnsCorrectValue()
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
        public void Department_Courses_DefaultsToEmptyList()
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
            var course = new Course { CourseID = 1, Title = "Algebra" };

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
            department.Budget = -100m;

            // Assert
            Assert.Equal(-100m, department.Budget);
        }
    }
}
