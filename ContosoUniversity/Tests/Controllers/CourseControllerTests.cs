using System;
using System.Collections.Generic;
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
            SeedDatabase();
            _controller = new CourseController(_context);
        }

        private void SeedDatabase()
        {
            var department = new Department { DepartmentID = 1, Name = "Engineering", Budget = 100000m, StartDate = new DateTime(2000, 1, 1) };
            _context.Departments.Add(department);

            _context.Courses.AddRange(
                new Course { CourseID = 1050, Title = "Chemistry", Credits = 3, DepartmentID = 1 },
                new Course { CourseID = 2050, Title = "Literature", Credits = 3, DepartmentID = 1 },
                new Course { CourseID = 3050, Title = "Calculus", Credits = 4, DepartmentID = 1 }
            );
            _context.SaveChanges();
        }

        [Fact]
        public void CourseController_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_controller);
        }

        [Fact]
        public async Task Index_ReturnsViewResult_WithListOfCourses()
        {
            // Act
            var result = await _controller.Index();

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            var model = Assert.IsAssignableFrom<List<Course>>(viewResult.Model);
            Assert.Equal(3, model.Count);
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
        public async Task Details_WithNonExistentId_ReturnsNotFound()
        {
            // Act
            var result = await _controller.Details(9999);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Details_WithValidId_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Details(1050);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Course>(viewResult.Model);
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
            var course = new Course
            {
                CourseID = 4050,
                Title = "Physics",
                Credits = 3,
                DepartmentID = 1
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
        public async Task Edit_Get_WithNullId_ReturnsBadRequest()
        {
            // Arrange
            int? nullId = null;

            // Act
            var result = await _controller.Edit(nullId);

            // Assert
            Assert.IsType<BadRequestResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithNonExistentId_ReturnsNotFound()
        {
            // Arrange
            int? id = 9999;

            // Act
            var result = await _controller.Edit(id);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithValidId_ReturnsViewResult()
        {
            // Arrange
            int? id = 1050;

            // Act
            var result = await _controller.Edit(id);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Course>(viewResult.Model);
        }

        [Fact]
        public async Task Edit_Post_WithValidModel_RedirectsToIndex()
        {
            // Arrange - use a fresh context and detach entity to avoid tracking conflict
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            using var freshContext = new SchoolContext(options);
            var dept = new Department { DepartmentID = 1, Name = "Engineering", Budget = 100000m, StartDate = new DateTime(2000, 1, 1) };
            freshContext.Departments.Add(dept);
            var seededCourse = new Course { CourseID = 5050, Title = "Original", Credits = 3, DepartmentID = 1 };
            freshContext.Courses.Add(seededCourse);
            freshContext.SaveChanges();
            freshContext.Entry(seededCourse).State = EntityState.Detached;
            var freshController = new CourseController(freshContext);

            var course = new Course { CourseID = 5050, Title = "Updated", Credits = 4, DepartmentID = 1 };

            // Act - explicitly call the Course overload
            var result = await freshController.Edit(course);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Edit_Post_WithInvalidModel_ReturnsViewResult()
        {
            // Arrange
            var course = new Course { CourseID = 9999 };
            _controller.ModelState.AddModelError("Title", "Required");

            // Act - explicitly call the Course overload
            var result = await _controller.Edit(course);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithNullId_ReturnsBadRequest()
        {
            // Act
            var result = await _controller.Delete(null);

            // Assert
            Assert.IsType<BadRequestResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithNonExistentId_ReturnsNotFound()
        {
            // Act
            var result = await _controller.Delete(9999);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithValidId_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Delete(1050);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Course>(viewResult.Model);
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

        public void Dispose()
        {
            _context.Dispose();
        }
    }
}
