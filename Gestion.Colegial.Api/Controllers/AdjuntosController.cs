using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.DataAccess.Repositories;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Registro de adjuntos genéricos (script 110). Los archivos viven en el ADM; aquí solo se guarda el registro.
    /// El permiso por entidad (quién puede ver, subir o quitar) lo decide el ADM en el servidor.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class AdjuntosController : ControllerBase
    {
        private readonly ICuentasRepository _repo;
        public AdjuntosController(ICuentasRepository repo) { _repo = repo; }

        [HttpPost("RegistrarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuId")]
        public async Task<IActionResult> Registrar([FromBody] AdjuntoRegistrarRequest r)
        {
            if (r.UsuId <= 0 || r.EntidadId <= 0 || string.IsNullOrWhiteSpace(r.Entidad)) return Ok(new { Ok = false, AdjId = 0 });
            Answer a = await _repo.AdjuntoInsert(r.Entidad!, r.EntidadId, r.Nombre ?? "archivo", r.Ruta ?? "", r.Tipo ?? "application/octet-stream", r.Tamano, r.UsuId);
            return Ok(new { Ok = !a.Access, AdjId = (a.Data as IdNuevoResult)?.Adj_Id ?? 0 });
        }

        [HttpGet("ListAsync")]
        public async Task<IActionResult> List(string entidad, int entidadId) =>
            Ok((await _repo.AdjuntoList(entidad, entidadId)).Lista());

        [HttpGet("FindAsync")]
        public async Task<IActionResult> Find(int id) =>
            Ok(((await _repo.AdjuntoFind(id)).Data as List<AdjuntoResult>)?.FirstOrDefault());

        [HttpPost("QuitarAsync")]
        public async Task<IActionResult> Quitar([FromBody] AdjuntoQuitarRequest r)
        {
            var fila = (await _repo.AdjuntoRemove(r.AdjId)).Data as PR_FilasResult;
            return Ok(new { Ok = fila is { Filas: > 0 } });
        }
    }

    public class AdjuntoRegistrarRequest
    {
        public string? Entidad { get; set; }
        public int EntidadId { get; set; }
        public string? Nombre { get; set; }
        public string? Ruta { get; set; }
        public string? Tipo { get; set; }
        public int Tamano { get; set; }
        public int UsuId { get; set; }
    }

    public class AdjuntoQuitarRequest { public int AdjId { get; set; } }
}
