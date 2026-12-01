using ContosoUniversity.Models;
using Xunit;

namespace ContosoUniversity.Tests.Models
{
    public class EnrollmentTests
    {
        [Fact]
        public void Enrollment_DefaultConstructor_SetsDefaultValues()
        {
            // Arrange & Act
            var enrollment = new Enrollment();

            // Assert
            Assert.Equal(0, enrollment.EnrollmentID);
            Assert.Equal(0, enrollment.CourseID);
            Assert.Equal(0, enrollment.StudentID);
            Assert.Null(enrollment.Grade);
        }

        [Fact]
        public void Enrollment_SetEnrollmentID_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.EnrollmentID = 1;

            // Assert
            Assert.Equal(1, enrollment.EnrollmentID);
        }

        [Fact]
        public void Enrollment_SetCourseID_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.CourseID = 1050;

            // Assert
            Assert.Equal(1050, enrollment.CourseID);
        }

        [Fact]
        public void Enrollment_SetStudentID_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.StudentID = 5;

            // Assert
            Assert.Equal(5, enrollment.StudentID);
        }

        [Fact]
        public void Enrollment_SetGrade_A_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.Grade = Grade.A;

            // Assert
            Assert.Equal(Grade.A, enrollment.Grade);
        }

        [Fact]
        public void Enrollment_SetGrade_B_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.Grade = Grade.B;

            // Assert
            Assert.Equal(Grade.B, enrollment.Grade);
        }

        [Fact]
        public void Enrollment_SetGrade_C_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.Grade = Grade.C;

            // Assert
            Assert.Equal(Grade.C, enrollment.Grade);
        }

        [Fact]
        public void Enrollment_SetGrade_D_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.Grade = Grade.D;

            // Assert
            Assert.Equal(Grade.D, enrollment.Grade);
        }

        [Fact]
        public void Enrollment_SetGrade_F_ReturnsCorrectValue()
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.Grade = Grade.F;

            // Assert
            Assert.Equal(Grade.F, enrollment.Grade);
        }

        [Fact]
        public void Enrollment_Grade_CanBeNull()
        {
            // Arrange
            var enrollment = new Enrollment { Grade = Grade.A };

            // Act
            enrollment.Grade = null;

            // Assert
            Assert.Null(enrollment.Grade);
        }

        [Fact]
        public void Grade_Enum_HasCorrectValues()
        {
            // Assert
            Assert.Equal(0, (int)Grade.A);
            Assert.Equal(1, (int)Grade.B);
            Assert.Equal(2, (int)Grade.C);
            Assert.Equal(3, (int)Grade.D);
            Assert.Equal(4, (int)Grade.F);
        }

        [Fact]
        public void Enrollment_FullInitialization_AllPropertiesSet()
        {
            // Arrange & Act
            var enrollment = new Enrollment
            {
                EnrollmentID = 1,
                CourseID = 1050,
                StudentID = 2,
                Grade = Grade.B
            };

            // Assert
            Assert.Equal(1, enrollment.EnrollmentID);
            Assert.Equal(1050, enrollment.CourseID);
            Assert.Equal(2, enrollment.StudentID);
            Assert.Equal(Grade.B, enrollment.Grade);
        }

        [Theory]
        [InlineData(Grade.A)]
        [InlineData(Grade.B)]
        [InlineData(Grade.C)]
        [InlineData(Grade.D)]
        [InlineData(Grade.F)]
        public void Enrollment_SetGrade_AllGrades_ReturnsCorrectValue(Grade grade)
        {
            // Arrange
            var enrollment = new Enrollment();

            // Act
            enrollment.Grade = grade;

            // Assert
            Assert.Equal(grade, enrollment.Grade);
        }
    }
}
