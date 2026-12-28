using System;
using System.Security.Cryptography;
using System.Web;

namespace ContosoUniversity.Security
{
    /// <summary>
    /// Adds Content-Security-Policy and the other security response headers to every response.
    /// Registered in Web.config under system.webServer/modules. Defence in depth together with
    /// a GCP Cloud Armor security policy (xss-stable preconfigured rule) on the load balancer.
    /// </summary>
    public class SecurityHeadersModule : IHttpModule
    {
        public const string NonceItemKey = "CspNonce";

        public void Init(HttpApplication context)
        {
            context.BeginRequest += OnBeginRequest;
            context.PreSendRequestHeaders += OnPreSendRequestHeaders;
        }

        private static void OnBeginRequest(object sender, EventArgs e)
        {
            var app = (HttpApplication)sender;
            EnsureNonce(app.Context);
        }

        private static void OnPreSendRequestHeaders(object sender, EventArgs e)
        {
            var app = (HttpApplication)sender;
            var response = app.Response;
            var request = app.Request;

            if (HttpRuntime.UsingIntegratedPipeline)
            {
                response.Headers.Remove("Server");
                response.Headers.Remove("X-Powered-By");
                response.Headers.Remove("X-AspNet-Version");
                response.Headers.Remove("X-AspNetMvc-Version");
            }

            string nonce = EnsureNonce(app.Context);

            string csp = "default-src 'self'; " +
                         "script-src 'self' 'nonce-" + nonce + "'; " +
                         "style-src 'self' 'nonce-" + nonce + "'; " +
                         "img-src 'self' data:; " +
                         "font-src 'self'; " +
                         "connect-src 'self'; " +
                         "frame-ancestors 'none'; " +
                         "form-action 'self'; " +
                         "base-uri 'self'; " +
                         "object-src 'none'";

            if (response.Headers["Content-Security-Policy"] == null)
            {
                response.AppendHeader("Content-Security-Policy", csp);
            }

            response.AppendHeader("X-Content-Type-Options", "nosniff");
            response.AppendHeader("X-Frame-Options", "DENY");
            response.AppendHeader("Referrer-Policy", "strict-origin-when-cross-origin");
            response.AppendHeader("Permissions-Policy", "camera=(), microphone=(), geolocation=(), payment=()");
            response.AppendHeader("Cross-Origin-Resource-Policy", "same-origin");
            response.AppendHeader("Cross-Origin-Opener-Policy", "same-origin");

            // TLS is terminated at the Google load balancer, which sets X-Forwarded-Proto.
            bool secure = request.IsSecureConnection ||
                          string.Equals(request.Headers["X-Forwarded-Proto"], "https", StringComparison.OrdinalIgnoreCase);
            if (secure)
            {
                response.AppendHeader("Strict-Transport-Security", "max-age=31536000; includeSubDomains");
            }
        }

        private static string EnsureNonce(HttpContext context)
        {
            var existing = context.Items[NonceItemKey] as string;
            if (existing != null)
            {
                return existing;
            }

            var bytes = new byte[18];
            using (var rng = RandomNumberGenerator.Create())
            {
                rng.GetBytes(bytes);
            }
            var nonce = Convert.ToBase64String(bytes);
            context.Items[NonceItemKey] = nonce;
            return nonce;
        }

        public void Dispose()
        {
        }
    }
}
