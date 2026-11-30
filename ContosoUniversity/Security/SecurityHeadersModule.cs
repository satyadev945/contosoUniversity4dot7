using System;
using System.Security.Cryptography;
using System.Web;

namespace ContosoUniversity.Security
{
    /// <summary>
    /// Adds Content-Security-Policy and the related security headers to every response.
    /// The per-request nonce is kept in HttpContext.Items["CspNonce"] for views that need it.
    /// </summary>
    public class SecurityHeadersModule : IHttpModule
    {
        public const string NonceItemKey = "CspNonce";

        public void Init(HttpApplication context)
        {
            context.PreSendRequestHeaders += AddSecurityHeaders;
        }

        private void AddSecurityHeaders(object sender, EventArgs e)
        {
            var app = (HttpApplication)sender;
            var response = app.Response;
            var request = app.Request;

            // Remove information disclosure headers
            response.Headers.Remove("Server");
            response.Headers.Remove("X-Powered-By");
            response.Headers.Remove("X-AspNet-Version");
            response.Headers.Remove("X-AspNetMvc-Version");

            string nonce = GetOrCreateNonce(app.Context);

            string csp = "default-src 'self'; " +
                         "script-src 'self' 'nonce-" + nonce + "' https://*.azureedge.net https://js.monitor.azure.com; " +
                         "style-src 'self' 'nonce-" + nonce + "' https://fonts.googleapis.com; " +
                         "img-src 'self' data: https:; " +
                         "font-src 'self' https://fonts.gstatic.com; " +
                         "connect-src 'self' https://*.azure.com https://*.applicationinsights.azure.com; " +
                         "frame-ancestors 'none'; " +
                         "form-action 'self'; " +
                         "base-uri 'self'; " +
                         "object-src 'none'";

            // Only add if not already set by the application
            if (response.Headers["Content-Security-Policy"] == null)
            {
                response.AppendHeader("Content-Security-Policy", csp);
            }

            response.AppendHeader("X-Content-Type-Options", "nosniff");
            response.AppendHeader("X-Frame-Options", "DENY");
            response.AppendHeader("Referrer-Policy", "strict-origin-when-cross-origin");
            response.AppendHeader("Permissions-Policy",
                "accelerometer=(), camera=(), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), payment=(), usb=()");

            if (request.IsSecureConnection)
            {
                response.AppendHeader("Strict-Transport-Security", "max-age=31536000; includeSubDomains");
            }
        }

        private static string GetOrCreateNonce(HttpContext context)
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
