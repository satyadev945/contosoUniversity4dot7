using System.Web.Mvc;

namespace ContosoUniversity.Controllers
{
    // Liveness/readiness endpoint for the container platform: GET /health answers {"status":"Healthy"}.
    // It does not touch the database, so it answers as soon as the application has started.
    public class HealthController : Controller
    {
        public ActionResult Index()
        {
            return Json(new { status = "Healthy" }, JsonRequestBehavior.AllowGet);
        }
    }
}
