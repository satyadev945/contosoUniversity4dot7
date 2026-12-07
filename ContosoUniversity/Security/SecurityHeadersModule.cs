using System;
using System.Web;

namespace ContosoUniversity.Security
{
    /// <summary>
    /// Adds the Content-Security-Policy header and the related browser security headers
    /// to every response. Registered in Web.config under system.webServer/modules.
    /// </summary>
    public class SecurityHeadersModule : IHttpModule
    {
        // The application serves only its own scripts, styles, fonts and images
        // (bundles under ~/Scripts and ~/Content), so everything is limited to 'self'.
        // Styles keep 'unsafe-inline' because the MVC views and the bootstrap theme emit inline style attributes.
        private const string ContentSecurityPolicy =
            "default-src 'self'; " +
            "script-src 'self'; " +
            "style-src 'self' 'unsafe-inline'; " +
            "img-src 'self' data:; " +
            "font-src 'self'; " +
            "connect-src 'self'; " +
            "frame-ancestors 'none'; " +
            "form-action 'self'; " +
            "base-uri 'self'; " +
            "object-src 'none'";

        public void Init(HttpApplication context)
        {
            context.PreSendRequestHeaders += OnPreSendRequestHeaders;
        }

        private static void OnPreSendRequestHeaders(object sender, EventArgs e)
        {
            var app = (HttpApplication)sender;
            var response = app.Response;
            var request = app.Request;

            response.Headers.Remove("Server");
            response.Headers.Remove("X-Powered-By");
            response.Headers.Remove("X-AspNet-Version");
            response.Headers.Remove("X-AspNetMvc-Version");

            response.Headers.Set("Content-Security-Policy", ContentSecurityPolicy);
            response.Headers.Set("X-Content-Type-Options", "nosniff");
            response.Headers.Set("X-Frame-Options", "DENY");
            response.Headers.Set("X-XSS-Protection", "1; mode=block");
            response.Headers.Set("Referrer-Policy", "strict-origin-when-cross-origin");
            response.Headers.Set("Permissions-Policy", "camera=(), microphone=(), geolocation=()");

            if (request.IsSecureConnection)
            {
                response.Headers.Set("Strict-Transport-Security", "max-age=31536000; includeSubDomains");
            }
        }

        public void Dispose()
        {
        }
    }
}
