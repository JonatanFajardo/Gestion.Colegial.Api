using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Elementos fijos del horario (espejo de Skuul "custom timetable items"): recreos, almuerzo,
    /// formación y actos por año lectivo, para todo el colegio, un nivel o una sección.
    /// - Leer ("Horario semanal" o "Listado de horarios"): lista, detalle, desplegables y choques.
    /// - Escribir ("Editar elementos del horario"): el usuario lo pone el servidor con el usuario firmado.
    /// Las escrituras responden { Ok, Id, ClasesEnChoque, Mensaje }.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class HorarioElementosController : ControllerBase
    {
        private const string Leer = "Horario semanal|Listado de horarios";
        private const string Editar = "Editar elementos del horario";

        private readonly IHorarioElementosService _service;

        public HorarioElementosController(IHorarioElementosService service)
        {
            _service = service;
        }

        /// <summary>Lista vacía en vez de "" cuando la lectura falla (el ADM espera un arreglo).</summary>
        private static object Lista(Answer answer) => answer.Access || answer.Data is string || answer.Data == null ? Array.Empty<object>() : answer.Data;

        private static IActionResult Escritura(ControllerBase c, Answer answer, string general)
        {
            if (answer.Access || answer.Data is not PR_tbHorarioElementos_EscrituraResult r)
                return c.Ok(new { Ok = false, Id = 0, ClasesEnChoque = 0, Mensaje = answer.Message ?? general });
            return c.Ok(new { Ok = true, r.Id, r.ClasesEnChoque, Mensaje = (string?)null });
        }

        [HttpGet("ListAsync")]
        [RequierePantalla(Leer)]
        public async Task<IActionResult> List(int aniId) => Ok(Lista(await _service.List(aniId)));

        [HttpGet("FindAsync")]
        [RequierePantalla(Leer)]
        public async Task<IActionResult> Find(int id)
        {
            Answer answer = await _service.Find(id);
            return Ok(answer.Access || answer.Data is string ? null : answer.Data);
        }

        [HttpGet("VisorAsync")]
        [RequierePantalla(Leer)]
        public async Task<IActionResult> Visor(int anio) => Ok(Lista(await _service.Visor(anio)));

        [HttpGet("SeccionesVisorAsync")]
        [RequierePantalla(Leer)]
        public async Task<IActionResult> SeccionesVisor(int anio) => Ok(Lista(await _service.SeccionesVisor(anio)));

        [HttpGet("OpcionesAsync")]
        [RequierePantalla(Leer)]
        public async Task<IActionResult> Opciones(string? nivel, int? aniId, int? nivId, int? cunId, int? mdaId) =>
            Ok(Lista(await _service.Opciones(nivel, aniId, nivId, cunId, mdaId)));

        [HttpGet("ChoqueAsync")]
        [RequierePantalla(Leer)]
        public async Task<IActionResult> Choque(int cunId, int secId, int? mdaId, int anio, int diaId, int horaInicio, int horaFin) =>
            Ok(Lista(await _service.Choque(cunId, secId, mdaId, anio, diaId, horaInicio, horaFin)));

        /// <summary>Clases que quedarían encima del elemento (para mostrar la lista antes de guardar).</summary>
        [HttpPost("AfectadasAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> Afectadas([FromBody] HorarioElementoGuardarDTO obj) => Ok(Lista(await _service.Afectadas(obj)));

        [HttpPost("GuardarAsync")]
        [RequierePantalla(Editar)]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        public async Task<IActionResult> Guardar([FromBody] HorarioElementoGuardarDTO obj) =>
            Escritura(this, await _service.Guardar(obj), "No se pudo guardar el elemento del horario.");

        [HttpPost("EliminarAsync")]
        [RequierePantalla(Editar)]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        public async Task<IActionResult> Eliminar([FromBody] HorarioElementoEliminarDTO obj) =>
            Escritura(this, await _service.Eliminar(obj), "No se pudo quitar el elemento del horario.");
    }
}
