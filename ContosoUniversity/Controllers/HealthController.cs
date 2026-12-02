using System.Web.Mvc;

namespace ContosoUniversity.Controllers
{
    // health-check-endpoint: GET /health answers a JSON status as soon as IIS has loaded the application.
    // It touches no database, so a pod's liveness and readiness probes do not depend on SQL Server.
    public class HealthController : Controller
    {
        [HttpGet]
        public ActionResult Index()
        {
            return Json(new { status = "Healthy" }, JsonRequestBehavior.AllowGet);
        }
    }
}
