using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.DataAccess.Repositories;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Bandeja de correos (script 110). El ADM manda el correo por SMTP y aquí deja el registro:
    /// Enviado, En prueba (sin SMTP configurado) o Error. Ver la bandeja es solo del administrador.
    /// Registrar no exige sesión: también lo usa "olvidé mi contraseña".
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class CorreosController : ControllerBase
    {
        private readonly ICuentasRepository _repo;
        public CorreosController(ICuentasRepository repo) { _repo = repo; }

        [HttpPost("RegistrarAsync")]
        public async Task<IActionResult> Registrar([FromBody] CorreoRegistrarRequest r)
        {
            string estado = r.Estado is "Enviado" or "En prueba" or "Error" ? r.Estado : "Error";
            Answer a = await _repo.CorreoInsert(Cortar(r.Para, 300) ?? "", Cortar(r.Asunto, 300) ?? "", r.Cuerpo, estado,
                Cortar(r.Error, 1000), Cortar(r.Origen, 100), r.UsuId > 0 ? r.UsuId : null, r.Sensible);
            return Ok(new { Ok = !a.Access, CorId = (a.Data as IdNuevoResult)?.Cor_Id ?? 0 });
        }

        [HttpGet("ListAsync")]
        [RequierePantalla("Bandeja de correos")]
        public async Task<IActionResult> List(string? estado, int? top) =>
            Ok((await _repo.CorreoList(estado is "Enviado" or "En prueba" or "Error" ? estado : null, Math.Clamp(top ?? 300, 1, 2000))).Lista());

        [HttpGet("FindAsync")]
        [RequierePantalla("Bandeja de correos")]
        public async Task<IActionResult> Find(int id) =>
            Ok(((await _repo.CorreoFind(id)).Data as List<CorreoSalidaResult>)?.FirstOrDefault());

        [HttpPost("ActualizarAsync")]
        [RequierePantalla("Bandeja de correos")]
        public async Task<IActionResult> Actualizar([FromBody] CorreoActualizarRequest r)
        {
            if (r.Estado is not ("Enviado" or "En prueba" or "Error")) return Ok(new { Ok = false });
            Answer a = await _repo.CorreoActualizar(r.CorId, r.Estado, Cortar(r.Error, 1000));
            return Ok(new { Ok = !a.Access });
        }

        private static string? Cortar(string? t, int max) => t == null ? null : (t.Length <= max ? t : t.Substring(0, max));
    }

    public class CorreoRegistrarRequest
    {
        public string? Para { get; set; }
        public string? Asunto { get; set; }
        public string? Cuerpo { get; set; }
        public string? Estado { get; set; }
        public string? Error { get; set; }
        public string? Origen { get; set; }
        public int UsuId { get; set; }
        public bool Sensible { get; set; }
    }

    public class CorreoActualizarRequest { public int CorId { get; set; } public string? Estado { get; set; } public string? Error { get; set; } }
}
