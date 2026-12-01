using System;
using System.Threading.Tasks;
using ContosoUniversity.DAL;
using ContosoUniversity.Models;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace ContosoUniversity.Tests.DAL
{
    public class SchoolContextTests : IDisposable
    {
        private readonly SchoolContext _context;

        public SchoolContextTests()
        {
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            _context = new SchoolContext(options);
        }

        [Fact]
        public void SchoolContext_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_context);
        }

        [Fact]
        public void SchoolContext_Courses_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.Courses);
        }

        [Fact]
        public void SchoolContext_Departments_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.Departments);
        }

        [Fact]
        public void SchoolContext_Enrollments_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.Enrollments);
        }

        [Fact]
        public void SchoolContext_Instructors_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.Instructors);
        }

        [Fact]
        public void SchoolContext_Students_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.Students);
        }

        [Fact]
        public void SchoolContext_OfficeAssignments_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.OfficeAssignments);
        }

        [Fact]
        public async Task SchoolContext_CanAddAndRetrieveStudent()
        {
            // Arrange
            var student = new Student
            {
                LastName = "TestStudent",
                FirstMidName = "Test",
                EnrollmentDate = new DateTime(2023, 9, 1)
            };

            // Act
            _context.Students.Add(student);
            await _context.SaveChangesAsync();

            // Assert
            var retrieved = await _context.Students.FindAsync(student.ID);
            Assert.NotNull(retrieved);
            Assert.Equal("TestStudent", retrieved.LastName);
        }

        [Fact]
        public async Task SchoolContext_CanAddAndRetrieveCourse()
        {
            // Arrange
            var department = new Department
            {
                Name = "Science",
                Budget = 50000m,
                StartDate = new DateTime(2000, 1, 1)
            };
            _context.Departments.Add(department);
            await _context.SaveChangesAsync();

            var course = new Course
            {
                CourseID = 1050,
                Title = "Chemistry",
                Credits = 3,
                DepartmentID = department.DepartmentID
            };

            // Act
            _context.Courses.Add(course);
            await _context.SaveChangesAsync();

            // Assert
            var retrieved = await _context.Courses.FindAsync(1050);
            Assert.NotNull(retrieved);
            Assert.Equal("Chemistry", retrieved.Title);
        }

        [Fact]
        public async Task SchoolContext_CanAddAndRetrieveInstructor()
        {
            // Arrange
            var instructor = new Instructor
            {
                LastName = "Smith",
                FirstMidName = "John",
                HireDate = new DateTime(2000, 1, 1)
            };

            // Act
            _context.Instructors.Add(instructor);
            await _context.SaveChangesAsync();

            // Assert
            var retrieved = await _context.Instructors.FindAsync(instructor.ID);
            Assert.NotNull(retrieved);
            Assert.Equal("Smith", retrieved.LastName);
        }

        [Fact]
        public async Task SchoolContext_CanAddAndRetrieveDepartment()
        {
            // Arrange
            var department = new Department
            {
                Name = "Mathematics",
                Budget = 75000m,
                StartDate = new DateTime(1990, 9, 1)
            };

            // Act
            _context.Departments.Add(department);
            await _context.SaveChangesAsync();

            // Assert
            var retrieved = await _context.Departments.FindAsync(department.DepartmentID);
            Assert.NotNull(retrieved);
            Assert.Equal("Mathematics", retrieved.Name);
        }

        [Fact]
        public async Task SchoolContext_CanAddAndRetrieveEnrollment()
        {
            // Arrange
            var student = new Student { LastName = "Doe", FirstMidName = "Jane", EnrollmentDate = DateTime.Now };
            _context.Students.Add(student);

            var department = new Department { Name = "Science", Budget = 50000m, StartDate = DateTime.Now };
            _context.Departments.Add(department);
            await _context.SaveChangesAsync();

            var course = new Course { CourseID = 2050, Title = "Biology", Credits = 3, DepartmentID = department.DepartmentID };
            _context.Courses.Add(course);
            await _context.SaveChangesAsync();

            var enrollment = new Enrollment
            {
                CourseID = 2050,
                StudentID = student.ID,
                Grade = Grade.A
            };

            // Act
            _context.Enrollments.Add(enrollment);
            await _context.SaveChangesAsync();

            // Assert
            var retrieved = await _context.Enrollments.FindAsync(enrollment.EnrollmentID);
            Assert.NotNull(retrieved);
            Assert.Equal(Grade.A, retrieved.Grade);
        }

        [Fact]
        public async Task SchoolContext_CanDeleteStudent()
        {
            // Arrange
            var student = new Student { LastName = "ToDelete", FirstMidName = "Test", EnrollmentDate = DateTime.Now };
            _context.Students.Add(student);
            await _context.SaveChangesAsync();

            // Act
            _context.Students.Remove(student);
            await _context.SaveChangesAsync();

            // Assert
            var retrieved = await _context.Students.FindAsync(student.ID);
            Assert.Null(retrieved);
        }

        [Fact]
        public async Task SchoolContext_CanUpdateStudent()
        {
            // Arrange
            var student = new Student { LastName = "Original", FirstMidName = "Test", EnrollmentDate = DateTime.Now };
            _context.Students.Add(student);
            await _context.SaveChangesAsync();

            // Act
            student.LastName = "Updated";
            await _context.SaveChangesAsync();

            // Assert
            var retrieved = await _context.Students.FindAsync(student.ID);
            Assert.NotNull(retrieved);
            Assert.Equal("Updated", retrieved.LastName);
        }

        public void Dispose()
        {
            _context.Dispose();
        }
    }
}
