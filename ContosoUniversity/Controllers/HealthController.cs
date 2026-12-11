using System.Web.Mvc;

namespace ContosoUniversity.Controllers
{
    // Liveness/readiness endpoint for the container platform: GET /health answers a JSON status
    // from start-up on, for as long as the IIS worker process runs. It does not touch the database.
    public class HealthController : Controller
    {
        [HttpGet]
        public ActionResult Index()
        {
            return Json(new { status = "Healthy" }, JsonRequestBehavior.AllowGet);
        }
    }
}
