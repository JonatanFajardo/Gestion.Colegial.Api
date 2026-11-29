using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Preferencias de avisos (script 099). Cada persona lee y cambia SOLO las suyas: el usuario
    /// (usuId / Usuario) lo pone el servidor con el usuario firmado. El resumen de cuántas personas
    /// silenciaron cada tipo es para quien administra el Centro de anuncios.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "usuId", "Usuario")]
    public class PreferenciasAvisosController : ControllerBase
    {
        private const string Propias = "Mi perfil|Portal de padres";

        private readonly IPreferenciasAvisosService _service;
        public PreferenciasAvisosController(IPreferenciasAvisosService service) { _service = service; }

        [HttpGet("ListAsync")]
        [RequierePantalla(Propias)]
        public async Task<IActionResult> List(int? usuId)
        {
            if (usuId is not > 0) return Ok(Array.Empty<object>());
            Answer answer = await _service.List(usuId.Value);
            return Ok(answer.Access || answer.Data is string ? Array.Empty<object>() : answer.Data);
        }

        [HttpPost("GuardarAsync")]
        [RequierePantalla(Propias)]
        public async Task<IActionResult> Guardar([FromBody] PreferenciasAvisosGuardarRequest request)
        {
            if (request.Usuario <= 0) return Ok(new { Ok = false, Mensaje = "No se pudo identificar su cuenta." });
            Answer answer = await _service.Guardar(request.Usuario, request.Silenciados ?? "");
            return Ok(answer.Access
                ? new { Ok = false, Mensaje = answer.Message ?? "No se pudieron guardar sus preferencias." }
                : new { Ok = true, Mensaje = (string?)null });
        }

        [HttpGet("ResumenAsync")]
        [RequierePantalla("Centro de anuncios")]
        public async Task<IActionResult> Resumen()
        {
            Answer answer = await _service.Resumen();
            return Ok(answer.Access || answer.Data is string ? Array.Empty<object>() : answer.Data);
        }
    }

    public class PreferenciasAvisosGuardarRequest
    {
        public int Usuario { get; set; }
        /// <summary>Tipos que la persona NO quiere ver, separados por coma.</summary>
        public string? Silenciados { get; set; }
    }
}
