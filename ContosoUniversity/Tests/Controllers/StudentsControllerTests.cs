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
    public class StudentsControllerTests : IDisposable
    {
        private readonly SchoolContext _context;
        private readonly StudentsController _controller;

        public StudentsControllerTests()
        {
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            _context = new SchoolContext(options);
            SeedDatabase();
            _controller = new StudentsController(_context);
        }

        private void SeedDatabase()
        {
            _context.Students.AddRange(
                new Student { ID = 1, LastName = "Alexander", FirstMidName = "Carson", EnrollmentDate = new DateTime(2010, 9, 1) },
                new Student { ID = 2, LastName = "Alonso", FirstMidName = "Meredith", EnrollmentDate = new DateTime(2012, 9, 1) },
                new Student { ID = 3, LastName = "Anand", FirstMidName = "Arturo", EnrollmentDate = new DateTime(2013, 9, 1) }
            );
            _context.SaveChanges();
        }

        [Fact]
        public void StudentsController_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_controller);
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
            var result = await _controller.Details(999);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Details_WithValidId_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Details(1);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Student>(viewResult.Model);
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
            var student = new Student
            {
                LastName = "TestStudent",
                FirstMidName = "New",
                EnrollmentDate = new DateTime(2023, 9, 1)
            };

            // Act
            var result = await _controller.Create(student);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Create_Post_WithInvalidModel_ReturnsViewResult()
        {
            // Arrange
            var student = new Student();
            _controller.ModelState.AddModelError("LastName", "Required");

            // Act
            var result = await _controller.Create(student);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithNullId_ReturnsBadRequest()
        {
            // Act
            var result = await _controller.Edit(null);

            // Assert
            Assert.IsType<BadRequestResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithNonExistentId_ReturnsNotFound()
        {
            // Act
            var result = await _controller.Edit(999);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithValidId_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Edit(1);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Student>(viewResult.Model);
        }

        [Fact]
        public async Task Delete_Get_WithNullId_ReturnsBadRequest()
        {
            // Arrange - use nullable int to call the GET overload
            int? nullId = null;

            // Act
            var result = await _controller.Delete(nullId);

            // Assert
            Assert.IsType<BadRequestResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithNonExistentId_ReturnsNotFound()
        {
            // Arrange - use nullable int to call the GET overload
            int? id = 999;

            // Act
            var result = await _controller.Delete(id);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithValidId_ReturnsViewResult()
        {
            // Arrange - use nullable int to call the GET overload
            int? id = 1;

            // Act
            var result = await _controller.Delete(id);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Student>(viewResult.Model);
        }

        [Fact]
        public async Task Delete_Get_WithSaveChangesError_SetsViewBagErrorMessage()
        {
            // Arrange
            int? id = 1;

            // Act
            var result = await _controller.Delete(id, saveChangesError: true);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.NotNull(_controller.ViewBag.ErrorMessage);
        }

        [Fact]
        public async Task Delete_Post_WithValidId_RedirectsToIndex()
        {
            // Arrange - use int (non-nullable) to call the POST overload
            int id = 2;

            // Act
            var result = await _controller.Delete(id);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Delete_Post_WithNonExistentId_RedirectsToIndex()
        {
            // Arrange - use int (non-nullable) to call the POST overload
            int id = 9999;

            // Act
            var result = await _controller.Delete(id);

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
