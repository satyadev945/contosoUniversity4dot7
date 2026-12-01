using System;
using ContosoUniversity.Models;
using Xunit;

namespace ContosoUniversity.Tests.Models
{
    public class OfficeAssignmentTests
    {
        [Fact]
        public void OfficeAssignment_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var officeAssignment = new OfficeAssignment();

            // Assert
            Assert.Equal(0, officeAssignment.InstructorID);
            Assert.Equal(string.Empty, officeAssignment.Location);
        }

        [Fact]
        public void OfficeAssignment_SetInstructorID_ReturnsCorrectValue()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();

            // Act
            officeAssignment.InstructorID = 5;

            // Assert
            Assert.Equal(5, officeAssignment.InstructorID);
        }

        [Fact]
        public void OfficeAssignment_SetLocation_ReturnsCorrectValue()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();

            // Act
            officeAssignment.Location = "Building A, Room 101";

            // Assert
            Assert.Equal("Building A, Room 101", officeAssignment.Location);
        }

        [Fact]
        public void OfficeAssignment_SetLocation_EmptyString_ReturnsEmptyString()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment { Location = "Room 101" };

            // Act
            officeAssignment.Location = string.Empty;

            // Assert
            Assert.Equal(string.Empty, officeAssignment.Location);
        }

        [Fact]
        public void OfficeAssignment_SetInstructorID_Zero_ReturnsZero()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment { InstructorID = 5 };

            // Act
            officeAssignment.InstructorID = 0;

            // Assert
            Assert.Equal(0, officeAssignment.InstructorID);
        }

        [Fact]
        public void OfficeAssignment_SetInstructor_ReturnsCorrectValue()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();
            var instructor = new Instructor { ID = 1, LastName = "Doe", FirstMidName = "Jane" };

            // Act
            officeAssignment.Instructor = instructor;

            // Assert
            Assert.NotNull(officeAssignment.Instructor);
            Assert.Equal(1, officeAssignment.Instructor.ID);
            Assert.Equal("Doe", officeAssignment.Instructor.LastName);
        }

        [Theory]
        [InlineData(1)]
        [InlineData(100)]
        [InlineData(999)]
        public void OfficeAssignment_SetInstructorID_VariousValues_ReturnsCorrectValue(int id)
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();

            // Act
            officeAssignment.InstructorID = id;

            // Assert
            Assert.Equal(id, officeAssignment.InstructorID);
        }
    }
}
