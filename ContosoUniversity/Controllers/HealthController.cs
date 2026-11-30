using System.Web.Mvc;

namespace ContosoUniversity.Controllers
{
    // Liveness/readiness endpoint for the container platform: GET /health (served by the default MVC route).
    // It answers from IIS as long as the application runs and does not touch the database.
    public class HealthController : Controller
    {
        [HttpGet]
        public ActionResult Index()
        {
            return Json(new { status = "Healthy" }, JsonRequestBehavior.AllowGet);
        }
    }
}
