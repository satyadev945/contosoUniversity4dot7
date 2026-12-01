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
            _controller = new InstructorController(_context);
            SeedDatabase();
        }

        private void SeedDatabase()
        {
            var instructors = new List<Instructor>
            {
                new Instructor { FirstMidName = "Kim", LastName = "Abercrombie", HireDate = new DateTime(1995, 3, 11) },
                new Instructor { FirstMidName = "Fadi", LastName = "Fakhouri", HireDate = new DateTime(2002, 7, 6) },
                new Instructor { FirstMidName = "Roger", LastName = "Harui", HireDate = new DateTime(1998, 7, 1) }
            };
            _context.Instructors.AddRange(instructors);
            _context.SaveChanges();
        }

        public void Dispose()
        {
            _controller.Dispose();
            _context.Dispose();
        }

        [Fact]
        public void InstructorController_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_controller);
        }

        [Fact]
        public async Task Index_NoParameters_ReturnsViewResult()
        {
            // Act
            var result = await _controller.Index(null, null);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Index_WithInstructorId_ReturnsViewResult()
        {
            // Arrange
            var instructor = _context.Instructors.First();

            // Act
            var result = await _controller.Index(instructor.ID, null);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Details_WithValidId_ReturnsViewResult()
        {
            // Arrange
            var instructor = _context.Instructors.First();

            // Act
            var result = await _controller.Details(instructor.ID);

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
            var instructor = new Instructor
            {
                FirstMidName = "New",
                LastName = "Instructor",
                HireDate = DateTime.Now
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
        public async Task Edit_Get_WithValidId_ReturnsViewResult()
        {
            // Arrange
            var instructor = _context.Instructors.First();
            int? id = instructor.ID;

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
            var existingInstructor = _context.Instructors.AsNoTracking().First();
            Instructor updatedInstructor = new Instructor
            {
                ID = existingInstructor.ID,
                FirstMidName = "Updated",
                LastName = "Instructor",
                HireDate = DateTime.Now
            };
            _context.ChangeTracker.Clear();

            // Act
            var result = await _controller.Edit(updatedInstructor);

            // Assert
            var redirectResult = Assert.IsType<RedirectToActionResult>(result);
            Assert.Equal("Index", redirectResult.ActionName);
        }

        [Fact]
        public async Task Edit_Post_WithInvalidModel_ReturnsViewResult()
        {
            // Arrange
            Instructor instructor = new Instructor { ID = 1, LastName = "Test", FirstMidName = "Test", HireDate = DateTime.Now };
            _controller.ModelState.AddModelError("LastName", "Required");

            // Act
            var result = await _controller.Edit(instructor);

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task Delete_Get_WithValidId_ReturnsViewResult()
        {
            // Arrange
            var instructor = _context.Instructors.First();
            int? id = instructor.ID;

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
            // Arrange
            var instructor = _context.Instructors.First();

            // Act
            var result = await _controller.DeleteConfirmed(instructor.ID);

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
