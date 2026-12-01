using Microsoft.AspNetCore.Mvc;

namespace ContosoUniversity.Controllers
{
    /// <summary>
    /// Health-check endpoint required for containerised deployments on Linux AKS.
    /// Kubernetes liveness and readiness probes should target GET /health.
    /// Added as part of the cz-dotnet-1023 remediation (Linux container migration).
    /// </summary>
    [ApiController]
    [Route("[controller]")]
    public class HealthController : ControllerBase
    {
        // GET /health
        [HttpGet]
        [Route("/health")]
        public IActionResult GetHealth()
        {
            return Ok(new
            {
                status  = "Healthy",
                service = "ContosoUniversity",
                timestamp = DateTime.UtcNow.ToString("o")
            });
        }
    }
}
