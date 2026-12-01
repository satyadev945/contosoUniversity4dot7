using System;
using System.Threading.Tasks;
using ContosoUniversity.Controllers;
using ContosoUniversity.DAL;
using ContosoUniversity.Models;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace ContosoUniversity.Tests.Controllers
{
    public class HomeControllerTests : IDisposable
    {
        private readonly SchoolContext _context;
        private readonly HomeController _controller;

        public HomeControllerTests()
        {
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            _context = new SchoolContext(options);
            SeedDatabase();
            _controller = new HomeController(_context);
        }

        private void SeedDatabase()
        {
            _context.Students.AddRange(
                new Student { ID = 1, LastName = "Alexander", FirstMidName = "Carson", EnrollmentDate = new DateTime(2010, 9, 1) },
                new Student { ID = 2, LastName = "Alonso", FirstMidName = "Meredith", EnrollmentDate = new DateTime(2010, 9, 1) },
                new Student { ID = 3, LastName = "Anand", FirstMidName = "Arturo", EnrollmentDate = new DateTime(2013, 9, 1) }
            );
            _context.SaveChanges();
        }

        [Fact]
        public void HomeController_Constructor_CreatesInstance()
        {
            // Assert
            Assert.NotNull(_controller);
        }

        [Fact]
        public void Index_ReturnsViewResult()
        {
            // Act
            var result = _controller.Index();

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task About_ReturnsViewResult()
        {
            // Act
            var result = await _controller.About();

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task About_ReturnsViewResult_WithEnrollmentData()
        {
            // Act
            var result = await _controller.About();

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.NotNull(viewResult.Model);
        }

        [Fact]
        public void Contact_ReturnsViewResult()
        {
            // Act
            var result = _controller.Contact();

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public void Contact_SetsViewBagMessage()
        {
            // Act
            var result = _controller.Contact();

            // Assert
            Assert.IsType<ViewResult>(result);
            Assert.Equal("Your contact page.", _controller.ViewBag.Message);
        }

        [Fact]
        public void Error_ReturnsViewResult()
        {
            // Act
            var result = _controller.Error();

            // Assert
            Assert.IsType<ViewResult>(result);
        }

        [Fact]
        public async Task About_WithNoStudents_ReturnsEmptyData()
        {
            // Arrange
            var options = new DbContextOptionsBuilder<SchoolContext>()
                .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
                .Options;
            using var emptyContext = new SchoolContext(options);
            var controller = new HomeController(emptyContext);

            // Act
            var result = await controller.About();

            // Assert
            var viewResult = Assert.IsType<ViewResult>(result);
            Assert.NotNull(viewResult.Model);
        }

        public void Dispose()
        {
            _context.Dispose();
        }
    }
}
