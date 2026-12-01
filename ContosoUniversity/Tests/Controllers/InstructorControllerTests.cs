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
    public class InstructorControllerTests : IDisposable
    {
        private readonly SchoolContext _context;
        private readonly InstructorController _controller;

        public InstructorControllerTests()
        {
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            _context = new SchoolContext(options);
            SeedDatabase();
            _controller = new InstructorController(_context);
        }

        private void SeedDatabase()
        {
            _context.Instructors.AddRange(
                new Instructor { ID = 1, LastName = "Abercrombie", FirstMidName = "Kim", HireDate = new DateTime(1995, 3, 11) },
                new Instructor { ID = 2, LastName = "Fakhouri", FirstMidName = "Fadi", HireDate = new DateTime(2002, 7, 6) },
                new Instructor { ID = 3, LastName = "Harui", FirstMidName = "Roger", HireDate = new DateTime(1998, 7, 1) }
            );
            _context.SaveChanges();
        }

        [Fact]
        public void InstructorController_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_controller);
        }

        [Fact]
        public async Task Index_WithNoParameters_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Index(null, null);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Index_WithInstructorId_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Index(1, null);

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
            Assert.IsType<Instructor>(viewResult.Model);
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
            var instructor = new Instructor
            {
                LastName = "NewInstructor",
                FirstMidName = "Test",
                HireDate = new DateTime(2020, 1, 1)
            };

            // Act
            var result = await _controller.Create(instructor);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Create_Post_WithInvalidModel_ReturnsViewResult()
        {
            // Arrange
            var instructor = new Instructor();
            _controller.ModelState.AddModelError("LastName", "Required");

            // Act
            var result = await _controller.Create(instructor);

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
            int? id = 999;

            // Act
            var result = await _controller.Edit(id);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Edit_Get_WithValidId_ReturnsViewResult()
        {
            // Arrange
            int? id = 1;

            // Act
            var result = await _controller.Edit(id);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Instructor>(viewResult.Model);
        }

        [Fact]
        public async Task Edit_Post_WithValidModel_RedirectsToIndex()
        {
            // Arrange - use a fresh context and detach entity to avoid tracking conflict
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            using var freshContext = new SchoolContext(options);
            var seededInstructor = new Instructor { ID = 10, LastName = "Original", FirstMidName = "Test", HireDate = new DateTime(2000, 1, 1) };
            freshContext.Instructors.Add(seededInstructor);
            freshContext.SaveChanges();
            freshContext.Entry(seededInstructor).State = EntityState.Detached;
            var freshController = new InstructorController(freshContext);

            var instructor = new Instructor { ID = 10, LastName = "Updated", FirstMidName = "Test", HireDate = new DateTime(2000, 1, 1) };

            // Act - explicitly call the Instructor overload
            var result = await freshController.Edit(instructor);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Edit_Post_WithInvalidModel_ReturnsViewResult()
        {
            // Arrange
            var instructor = new Instructor { ID = 9999 };
            _controller.ModelState.AddModelError("LastName", "Required");

            // Act - explicitly call the Instructor overload
            var result = await _controller.Edit(instructor);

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
            var result = await _controller.Delete(999);

            // Assert
            Assert.IsType<NotFoundResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithValidId_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Delete(1);

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.IsType<Instructor>(viewResult.Model);
        }

        [Fact]
        public async Task DeleteConfirmed_WithValidId_RedirectsToIndex()
        {
            // Act
            var result = await _controller.DeleteConfirmed(1);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task DeleteConfirmed_WithNonExistentId_RedirectsToIndex()
        {
            // Act
            var result = await _controller.DeleteConfirmed(999);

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
