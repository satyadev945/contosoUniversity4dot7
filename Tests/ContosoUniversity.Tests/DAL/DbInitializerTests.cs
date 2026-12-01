using System;
using System.Linq;
using ContosoUniversity.DAL;
using ContosoUniversity.Models;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace ContosoUniversity.Tests.DAL
{
    public class DbInitializerTests : IDisposable
    {
        private readonly SchoolContext _context;

        public DbInitializerTests()
        {
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            _context = new SchoolContext(options);
        }

        public void Dispose()
        {
            _context.Dispose();
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsStudentsWhenEmpty()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            Assert.True(_context.Students.Any());
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsEightStudents()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            Assert.Equal(8, _context.Students.Count());
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsCoursesWhenEmpty()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            Assert.True(_context.Courses.Any());
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsSevenCourses()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            Assert.Equal(7, _context.Courses.Count());
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsEnrollmentsWhenEmpty()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            Assert.True(_context.Enrollments.Any());
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsTwelveEnrollments()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            Assert.Equal(12, _context.Enrollments.Count());
        }

        [Fact]
        public void DbInitializer_Initialize_DoesNotSeedWhenStudentsExist()
        {
            // Arrange - add a student first
            var existingStudent = new Student
            {
                FirstMidName = "Existing",
                LastName = "Student",
                EnrollmentDate = DateTime.Now
            };
            _context.Students.Add(existingStudent);
            _context.SaveChanges();

            // Act
            DbInitializer.Initialize(_context);

            // Assert - should still only have 1 student (the existing one)
            Assert.Equal(1, _context.Students.Count());
        }

        [Fact]
        public void DbInitializer_Initialize_CalledTwice_DoesNotDuplicateData()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);
            DbInitializer.Initialize(_context); // Call again

            // Assert - should still have 8 students
            Assert.Equal(8, _context.Students.Count());
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsCarsonAlexander()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            var student = _context.Students.FirstOrDefault(s => s.LastName == "Alexander");
            Assert.NotNull(student);
            Assert.Equal("Carson", student.FirstMidName);
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsChemistryCourse()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            var course = _context.Courses.FirstOrDefault(c => c.CourseID == 1050);
            Assert.NotNull(course);
            Assert.Equal("Chemistry", course.Title);
            Assert.Equal(3, course.Credits);
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsEnrollmentWithGradeA()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            var enrollment = _context.Enrollments.FirstOrDefault(e => e.Grade == Grade.A);
            Assert.NotNull(enrollment);
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsEnrollmentWithNullGrade()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            var enrollment = _context.Enrollments.FirstOrDefault(e => e.Grade == null);
            Assert.NotNull(enrollment);
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsAllGradeTypes()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            Assert.True(_context.Enrollments.Any(e => e.Grade == Grade.A));
            Assert.True(_context.Enrollments.Any(e => e.Grade == Grade.B));
            Assert.True(_context.Enrollments.Any(e => e.Grade == Grade.C));
            Assert.True(_context.Enrollments.Any(e => e.Grade == Grade.F));
        }

        [Fact]
        public void DbInitializer_Initialize_SeedsStudentsWithCorrectEnrollmentDates()
        {
            // Arrange - empty database

            // Act
            DbInitializer.Initialize(_context);

            // Assert
            var student = _context.Students.FirstOrDefault(s => s.LastName == "Alexander");
            Assert.NotNull(student);
            Assert.Equal(new DateTime(2005, 9, 1), student.EnrollmentDate);
        }
    }
}
