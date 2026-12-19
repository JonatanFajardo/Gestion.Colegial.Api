using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Repositories;
using Gestion.Colegial.Entities;
using Microsoft.AspNetCore.Mvc;
using System.Threading.Tasks;
using Gestion.Colegial.Api.Seguridad;

namespace Gestion.Colegial.Api.Controllers
{
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "usuId")]
    public class PerfilController : ControllerBase
    {
        private readonly IPerfilService _service;
        private readonly ICuentasRepository _cuentas;

        public PerfilController(IPerfilService service, ICuentasRepository cuentas)
        {
            _service = service;
            _cuentas = cuentas;
        }

        /// <summary>Id de la persona dueña de la cuenta (para nombrar su foto).</summary>
        [HttpGet("PerIdAsync")]
        public async Task<IActionResult> PerId(int usuId)
        {
            var fila = (await _cuentas.PerIdDeUsuario(usuId)).Data as List<Gestion.Colegial.Entities.Entities.PerIdResult>;
            var perId = fila?.FirstOrDefault()?.Per_Id;
            return Ok(new { Per_Id = perId ?? 0 });
        }

        /// <summary>Guarda (o quita, si viene vacía) la dirección de la foto de la persona de la cuenta.</summary>
        [HttpPost("ImagenAsync")]
        public async Task<IActionResult> Imagen([FromBody] PerfilImagenRequest request)
        {
            string? imagen = string.IsNullOrWhiteSpace(request.Imagen) ? null : request.Imagen.Trim();
            if (imagen != null && imagen.Length > 100) return Ok(new { Ok = false, Mensaje = "La dirección de la foto es muy larga." });
            Answer a = await _cuentas.PerfilImagen(request.UsuId, imagen);
            bool ok = !a.Access && a.Data is Gestion.Colegial.Entities.Entities.PerIdResult { Filas: > 0 };
            return Ok(new { Ok = ok, Mensaje = ok ? (string?)null : "Su cuenta no está ligada a una persona: no se puede guardar la foto." });
        }

        [HttpGet("FindAsync")]
        public async Task<IActionResult> Find(int usuId)
        {
            Answer answer = await _service.Find(usuId);
            return Ok(answer.Data);
        }
    }

    public class PerfilImagenRequest
    {
        public int UsuId { get; set; }
        public string? Imagen { get; set; }
    }
}
