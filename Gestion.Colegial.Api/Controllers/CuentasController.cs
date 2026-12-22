using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Services;
using Gestion.Colegial.DataAccess.Repositories;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;
using System.Net;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Cuentas de usuario (script 111): recuperar contraseña, invitar, bloquear, sesiones y accesos.
    /// Los enlaces los crea la API (guarda solo su huella) y se los devuelve al ADM, que manda el correo.
    /// Las acciones sin atributo se llaman sin sesión (recuperar contraseña y activar invitación).
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class CuentasController : ControllerBase
    {
        private readonly ICuentasService _service;
        private readonly ICuentasRepository _repo;
        private readonly IUsuarioActual _usuarioActual;

        public CuentasController(ICuentasService service, ICuentasRepository repo, IUsuarioActual usuarioActual)
        {
            _service = service;
            _repo = repo;
            _usuarioActual = usuarioActual;
        }

        private string? Ip(string? enviada)
        {
            if (!string.IsNullOrWhiteSpace(enviada) && enviada.Length <= 45 && IPAddress.TryParse(enviada.Trim(), out IPAddress? ip))
                return (ip.IsIPv4MappedToIPv6 ? ip.MapToIPv4() : ip).ToString();
            return null;
        }

        // ───────── Sin sesión ─────────

        /// <summary>Devuelve un enlace por cada cuenta que coincide y tiene correo. El ADM siempre responde igual a la persona.</summary>
        [HttpPost("SolicitarRecuperacionAsync")]
        public async Task<IActionResult> SolicitarRecuperacion([FromBody] IdentificadorRequest request) =>
            Ok(await _service.SolicitarRecuperacion(request.Identificador ?? ""));

        [HttpPost("ValidarEnlaceAsync")]
        public async Task<IActionResult> ValidarEnlace([FromBody] TokenRequest request) =>
            Ok(await _service.Validar(request.Token ?? ""));

        [HttpPost("RestablecerConEnlaceAsync")]
        public async Task<IActionResult> RestablecerConEnlace([FromBody] RestablecerRequest request) =>
            Ok(await _service.RestablecerConToken(request.Token ?? "", request.Contrasena ?? "", Ip(request.IpCliente)));

        [HttpPost("ActivarInvitacionAsync")]
        public async Task<IActionResult> ActivarInvitacion([FromBody] ActivarRequest request) =>
            Ok(await _service.ActivarInvitacion(request.Token ?? "", request.Usuario ?? "", request.Contrasena ?? ""));

        // ───────── Administración de usuarios ─────────

        [HttpPost("EnlaceDeUsuarioAsync")]
        [RequierePantalla("Editar usuarios|Listado de usuarios")]
        [DatoDelServidor(DatoUsuario.Usuario, "Actor")]
        public async Task<IActionResult> EnlaceDeUsuario([FromBody] UsuarioActorRequest request) =>
            Ok(await _service.EnlaceParaUsuario(request.UsuId, request.Actor));

        [HttpPost("InvitarAsync")]
        [RequierePantalla("Crear usuarios|Listado de usuarios")]
        [DatoDelServidor(DatoUsuario.Usuario, "Actor")]
        public async Task<IActionResult> Invitar([FromBody] InvitarRequest request) =>
            Ok(await _service.Invitar(request.EmpId, request.RolId, request.Actor));

        [HttpPost("BloquearAsync")]
        [RequierePantalla("Editar usuarios|Listado de usuarios")]
        [DatoDelServidor(DatoUsuario.Usuario, "Actor")]
        public async Task<IActionResult> Bloquear([FromBody] BloquearRequest request) =>
            Ok(await _service.Bloquear(request.UsuId, request.Bloquear, request.Actor, Ip(request.IpCliente)));

        // ───────── Sesiones y accesos ─────────

        /// <summary>La propia persona cierra su sesión (al salir).</summary>
        [HttpPost("CerrarMiSesionAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuId")]
        public async Task<IActionResult> CerrarMiSesion([FromBody] CerrarSesionRequest request)
        {
            if (request.SesId <= 0) return Ok(new { Ok = true });
            await _repo.SesionCerrarPropia(request.SesId, request.UsuId);
            return Ok(new { Ok = true });
        }

        /// <summary>Un administrador cierra la sesión de otra persona. Responde de quién era (para que el ADM olvide su caché).</summary>
        [HttpPost("CerrarSesionAjenaAsync")]
        [RequierePantalla("Sesiones activas")]
        [DatoDelServidor(DatoUsuario.Usuario, "Actor")]
        public async Task<IActionResult> CerrarSesionAjena([FromBody] CerrarSesionAjenaRequest request)
        {
            // Solo admin: ver la lista no basta para sacar a otros.
            var yo = await _usuarioActual.ObtenerAsync();
            if (_usuarioActual.ModoSeguro && yo?.EsAdmin != true) return StatusCode(403, new { Message = "Solo el administrador puede cerrar sesiones de otras personas." });

            var fila = (await _repo.SesionCerrarAjena(request.SesId, request.Actor, Ip(request.IpCliente))).Data as UsuarioIdResult;
            return Ok(new { Ok = fila is { Usu_Id: > 0 }, UsuId = fila?.Usu_Id ?? 0 });
        }

        [HttpGet("AccesosAsync")]
        [RequierePantalla("Bitácora de actividad")]
        public async Task<IActionResult> Accesos(DateTime? desde, DateTime? hasta, string? usuario, string? resultado, int? top) =>
            Ok((await _repo.AccesoList(desde, hasta, string.IsNullOrWhiteSpace(usuario) ? null : usuario.Trim(),
                resultado is "Exitoso" or "Fallido" or "Bloqueado" ? resultado : null, Math.Clamp(top ?? 1000, 1, 5000))).Lista());
    }

    public class IdentificadorRequest { public string? Identificador { get; set; } }
    public class TokenRequest { public string? Token { get; set; } }
    public class RestablecerRequest { public string? Token { get; set; } public string? Contrasena { get; set; } public string? IpCliente { get; set; } }
    public class ActivarRequest { public string? Token { get; set; } public string? Usuario { get; set; } public string? Contrasena { get; set; } }
    public class UsuarioActorRequest { public int UsuId { get; set; } public int Actor { get; set; } }
    public class InvitarRequest { public int EmpId { get; set; } public int RolId { get; set; } public int Actor { get; set; } }
    public class BloquearRequest { public int UsuId { get; set; } public bool Bloquear { get; set; } public int Actor { get; set; } public string? IpCliente { get; set; } }
    public class CerrarSesionRequest { public int SesId { get; set; } public int UsuId { get; set; } }
    public class CerrarSesionAjenaRequest { public int SesId { get; set; } public int Actor { get; set; } public string? IpCliente { get; set; } }
}
