using System.Web.Mvc;

namespace ContosoUniversity.Controllers
{
    public class HealthController : Controller
    {
        // GET /health : answers a JSON status as long as the application runs
        public ActionResult Index()
        {
            return Json(new { status = "Healthy" }, JsonRequestBehavior.AllowGet);
        }
    }
}
