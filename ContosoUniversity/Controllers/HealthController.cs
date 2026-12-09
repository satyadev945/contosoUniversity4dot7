using System;
using System.Web.Mvc;

namespace ContosoUniversity.Controllers
{
    public class HealthController : Controller
    {
        // GET: /health
        public ActionResult Index()
        {
            return Json(new
            {
                status = "Healthy",
                timestamp = DateTime.UtcNow
            }, JsonRequestBehavior.AllowGet);
        }
    }
}
