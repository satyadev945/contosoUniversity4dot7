using System;
using System.Collections.Generic;
using System.Linq;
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

        public void Dispose()
        {
            _context.Dispose();
        }

        [Fact]
        public void SchoolContext_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_context);
        }

        [Fact]
        public void SchoolContext_Students_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.Students);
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
        public void SchoolContext_OfficeAssignments_DbSetIsNotNull()
        {
            // Assert
            Assert.NotNull(_context.OfficeAssignments);
        }

        [Fact]
        public void SchoolContext_AddStudent_SavesSuccessfully()
        {
            // Arrange
            var student = new Student
            {
                FirstMidName = "John",
                LastName = "Doe",
                EnrollmentDate = DateTime.Parse("2023-09-01")
            };

            // Act
            _context.Students.Add(student);
            _context.SaveChanges();

            // Assert
            Assert.Equal(1, _context.Students.Count());
        }

        [Fact]
        public void SchoolContext_AddCourse_SavesSuccessfully()
        {
            // Arrange
            var course = new Course
            {
                CourseID = 1050,
                Title = "Chemistry",
                Credits = 3
            };

            // Act
            _context.Courses.Add(course);
            _context.SaveChanges();

            // Assert
            Assert.Equal(1, _context.Courses.Count());
        }

        [Fact]
        public void SchoolContext_AddDepartment_SavesSuccessfully()
        {
            // Arrange
            var department = new Department
            {
                Name = "Science",
                Budget = 100000m,
                StartDate = DateTime.Parse("2000-01-01")
            };

            // Act
            _context.Departments.Add(department);
            _context.SaveChanges();

            // Assert
            Assert.Equal(1, _context.Departments.Count());
        }

        [Fact]
        public void SchoolContext_AddInstructor_SavesSuccessfully()
        {
            // Arrange
            var instructor = new Instructor
            {
                FirstMidName = "Jane",
                LastName = "Smith",
                HireDate = DateTime.Parse("2010-01-15")
            };

            // Act
            _context.Instructors.Add(instructor);
            _context.SaveChanges();

            // Assert
            Assert.Equal(1, _context.Instructors.Count());
        }

        [Fact]
        public void SchoolContext_AddEnrollment_SavesSuccessfully()
        {
            // Arrange
            var student = new Student { FirstMidName = "John", LastName = "Doe", EnrollmentDate = DateTime.Now };
            var course = new Course { CourseID = 1050, Title = "Chemistry", Credits = 3 };
            _context.Students.Add(student);
            _context.Courses.Add(course);
            _context.SaveChanges();

            var enrollment = new Enrollment
            {
                StudentID = student.ID,
                CourseID = course.CourseID,
                Grade = Grade.A
            };

            // Act
            _context.Enrollments.Add(enrollment);
            _context.SaveChanges();

            // Assert
            Assert.Equal(1, _context.Enrollments.Count());
        }

        [Fact]
        public void SchoolContext_AddOfficeAssignment_SavesSuccessfully()
        {
            // Arrange
            var instructor = new Instructor { FirstMidName = "Jane", LastName = "Smith", HireDate = DateTime.Now };
            _context.Instructors.Add(instructor);
            _context.SaveChanges();

            var officeAssignment = new OfficeAssignment
            {
                InstructorID = instructor.ID,
                Location = "Room 101"
            };

            // Act
            _context.OfficeAssignments.Add(officeAssignment);
            _context.SaveChanges();

            // Assert
            Assert.Equal(1, _context.OfficeAssignments.Count());
        }

        [Fact]
        public void SchoolContext_RemoveStudent_DeletesSuccessfully()
        {
            // Arrange
            var student = new Student { FirstMidName = "John", LastName = "Doe", EnrollmentDate = DateTime.Now };
            _context.Students.Add(student);
            _context.SaveChanges();

            // Act
            _context.Students.Remove(student);
            _context.SaveChanges();

            // Assert
            Assert.Equal(0, _context.Students.Count());
        }

        [Fact]
        public void SchoolContext_UpdateStudent_UpdatesSuccessfully()
        {
            // Arrange
            var student = new Student { FirstMidName = "John", LastName = "Doe", EnrollmentDate = DateTime.Now };
            _context.Students.Add(student);
            _context.SaveChanges();

            // Act
            student.LastName = "Updated";
            _context.SaveChanges();

            // Assert
            var updatedStudent = _context.Students.Find(student.ID);
            Assert.Equal("Updated", updatedStudent!.LastName);
        }

        [Fact]
        public void SchoolContext_FindStudent_ReturnsCorrectStudent()
        {
            // Arrange
            var student = new Student { FirstMidName = "John", LastName = "Doe", EnrollmentDate = DateTime.Now };
            _context.Students.Add(student);
            _context.SaveChanges();

            // Act
            var found = _context.Students.Find(student.ID);

            // Assert
            Assert.NotNull(found);
            Assert.Equal("Doe", found.LastName);
        }

        [Fact]
        public void SchoolContext_Students_EmptyDatabase_ReturnsEmpty()
        {
            // Act
            var students = _context.Students.ToList();

            // Assert
            Assert.Empty(students);
        }

        [Fact]
        public void SchoolContext_AddMultipleStudents_SavesAll()
        {
            // Arrange
            var students = new List<Student>
            {
                new Student { FirstMidName = "Alice", LastName = "Smith", EnrollmentDate = DateTime.Now },
                new Student { FirstMidName = "Bob", LastName = "Jones", EnrollmentDate = DateTime.Now },
                new Student { FirstMidName = "Charlie", LastName = "Brown", EnrollmentDate = DateTime.Now }
            };

            // Act
            _context.Students.AddRange(students);
            _context.SaveChanges();

            // Assert
            Assert.Equal(3, _context.Students.Count());
        }
    }
}
