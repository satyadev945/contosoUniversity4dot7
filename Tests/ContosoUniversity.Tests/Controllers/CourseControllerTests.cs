using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using ContosoUniversity.Controllers;
using ContosoUniversity.DAL;
using ContosoUniversity.Models;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace ContosoUniversity.Tests.Controllers
{
    public class CourseControllerTests : IDisposable
    {
        private readonly SchoolContext _context;
        private readonly CourseController _controller;

        public CourseControllerTests()
        {
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            _context = new SchoolContext(options);
            _controller = new CourseController(_context);
            SeedDatabase();
        }

        private void SeedDatabase()
        {
            var department = new Department
            {
                Name = "Science",
                Budget = 100000m,
                StartDate = new DateTime(2000, 1, 1)
            };
            _context.Departments.Add(department);
            _context.SaveChanges();

            var courses = new List<Course>
            {
                new Course { CourseID = 1050, Title = "Chemistry", Credits = 3, DepartmentID = department.DepartmentID },
                new Course { CourseID = 4022, Title = "Microeconomics", Credits = 3, DepartmentID = department.DepartmentID },
                new Course { CourseID = 4041, Title = "Macroeconomics", Credits = 3, DepartmentID = department.DepartmentID }
            };
            _context.Courses.AddRange(courses);
            _context.SaveChanges();
        }

        public void Dispose()
        {
            _controller.Dispose();
            _context.Dispose();
        }

        [Fact]
        public void CourseController_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_controller);
        }

        [Fact]
        public async Task Index_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Index();

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Index_ReturnsViewWithCourseList()
        {
            // Act
            var result = await _controller.Index();

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            var model = Assert.IsAssignableFrom<List<Course>>(viewResult.Model);
            Assert.Equal(3, model.Count);
        }

        [Fact]
        public async Task Details_WithValidId_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Details(1050);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Details_WithNullId_ReturnsBadRequest()
        {
            // Act
            var result = await _controller.Details(null);

            // Assert
            Assert.IsType<BadRequestResult>(result);
        }

        [Fact]
        public async Task Details_WithInvalidId_ReturnsNotFound()
        {
            // Act
            var result = await _controller.Details(9999);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public void Create_Get_ReturnsViewResult()
        {
            // Act
            var result = _controller.Create();

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Create_Post_WithValidModel_RedirectsToIndex()
        {
            // Arrange
            var department = _context.Departments.First();
            var course = new Course
            {
                CourseID = 9999,
                Title = "New Course",
                Credits = 3,
                DepartmentID = department.DepartmentID
            };

            // Act
            var result = await _controller.Create(course);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Create_Post_WithInvalidModel_ReturnsViewResult()
        {
            // Arrange
            var course = new Course();
            _controller.ModelState.AddModelError("Title", "Required");

            // Act
            var result = await _controller.Create(course);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithValidId_ReturnsViewResult()
        {
            // Arrange
            int? id = 1050;

            // Act
            var result = await _controller.Edit(id);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithNullId_ReturnsBadRequest()
        {
            // Arrange
            int? id = null;

            // Act
            var result = await _controller.Edit(id);

            // Assert
            Assert.IsType<BadRequestResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithInvalidId_ReturnsNotFound()
        {
            // Arrange
            int? id = 9999;

            // Act
            var result = await _controller.Edit(id);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Edit_Post_WithValidModel_RedirectsToIndex()
        {
            // Arrange
            // Use AsNoTracking to avoid tracking conflict with seeded data
            var department = _context.Departments.AsNoTracking().First();
            Course course = new Course
            {
                CourseID = 9998,
                Title = "Updated Chemistry",
                Credits = 4,
                DepartmentID = department.DepartmentID
            };
            _context.Courses.Add(course);
            _context.SaveChanges();
            _context.ChangeTracker.Clear();

            // Act
            var result = await _controller.Edit(course);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Edit_Post_WithInvalidModel_ReturnsViewResult()
        {
            // Arrange
            Course course = new Course { CourseID = 1050, Title = "Chemistry", Credits = 3, DepartmentID = 1 };
            _controller.ModelState.AddModelError("Title", "Required");

            // Act
            var result = await _controller.Edit(course);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithValidId_ReturnsViewResult()
        {
            // Arrange
            int? id = 1050;

            // Act
            var result = await _controller.Delete(id);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithNullId_ReturnsBadRequest()
        {
            // Arrange
            int? id = null;

            // Act
            var result = await _controller.Delete(id);

            // Assert
            Assert.IsType<BadRequestResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithInvalidId_ReturnsNotFound()
        {
            // Arrange
            int? id = 9999;

            // Act
            var result = await _controller.Delete(id);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task DeleteConfirmed_WithValidId_RedirectsToIndex()
        {
            // Act
            var result = await _controller.DeleteConfirmed(1050);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task DeleteConfirmed_WithNonExistentId_RedirectsToIndex()
        {
            // Act
            var result = await _controller.DeleteConfirmed(9999);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }
    }
}
