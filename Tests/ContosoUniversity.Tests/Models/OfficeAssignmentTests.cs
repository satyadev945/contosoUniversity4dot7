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
            officeAssignment.InstructorID = 7;

            // Assert
            Assert.Equal(7, officeAssignment.InstructorID);
        }

        [Fact]
        public void OfficeAssignment_SetLocation_ReturnsCorrectValue()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();

            // Act
            officeAssignment.Location = "Room 101";

            // Assert
            Assert.Equal("Room 101", officeAssignment.Location);
        }

        [Fact]
        public void OfficeAssignment_SetLocation_EmptyString_ReturnsEmptyString()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();

            // Act
            officeAssignment.Location = string.Empty;

            // Assert
            Assert.Equal(string.Empty, officeAssignment.Location);
        }

        [Fact]
        public void OfficeAssignment_SetInstructor_ReturnsCorrectValue()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();
            var instructor = new Instructor { ID = 1, LastName = "Smith", FirstMidName = "John" };

            // Act
            officeAssignment.Instructor = instructor;

            // Assert
            Assert.NotNull(officeAssignment.Instructor);
            Assert.Equal(1, officeAssignment.Instructor.ID);
            Assert.Equal("Smith", officeAssignment.Instructor.LastName);
        }

        [Fact]
        public void OfficeAssignment_FullInitialization_AllPropertiesSet()
        {
            // Arrange
            var instructor = new Instructor { ID = 3, LastName = "Jones", FirstMidName = "Alice" };

            // Act
            var officeAssignment = new OfficeAssignment
            {
                InstructorID = 3,
                Location = "Building A, Room 205",
                Instructor = instructor
            };

            // Assert
            Assert.Equal(3, officeAssignment.InstructorID);
            Assert.Equal("Building A, Room 205", officeAssignment.Location);
            Assert.NotNull(officeAssignment.Instructor);
            Assert.Equal("Jones", officeAssignment.Instructor.LastName);
        }

        [Fact]
        public void OfficeAssignment_Location_WithLongString_ReturnsCorrectValue()
        {
            // Arrange
            var officeAssignment = new OfficeAssignment();
            var longLocation = "Building Complex Alpha, Wing B, Floor 3, Room 301";

            // Act
            officeAssignment.Location = longLocation;

            // Assert
            Assert.Equal(longLocation, officeAssignment.Location);
        }
    }
}
