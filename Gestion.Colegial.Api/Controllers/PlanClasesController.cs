using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Microsoft.AspNetCore.Mvc;
using System.Threading.Tasks;
using Gestion.Colegial.Api.Seguridad;

namespace Gestion.Colegial.Api.Controllers
{
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "UsuarioRegistra", "UsuarioModifica", "Usuario")]
    [AlcanceEmpleado("Ver todos los planes de clases", "empId")]
    public class PlanClasesController : ControllerBase
    {
        private readonly IPlanClasesService _service;
        private readonly IDocenteCalendarioService _docente;
        public PlanClasesController(IPlanClasesService service, IDocenteCalendarioService docente) { _service = service; _docente = docente; }

        // ───────── Plan por grupo y copiar (script 120) ─────────

        /// <summary>Grupos (materia + sección) del docente en un año: { Anio, Anios[], Grupos[] }.</summary>
        [HttpGet("GruposAsync")]
        public async Task<IActionResult> Grupos(int? empId, int? anio) => Content(await _docente.PlanGrupos(empId, anio), "application/json");

        /// <summary>Crea (Pla_Id = 0) o cambia una semana del plan; el docente solo en sus grupos.</summary>
        [HttpPost("GuardarAsync")]
        public async Task<IActionResult> Guardar([FromBody] PlanGuardarDTO obj) => Content(await _docente.PlanGuardar(obj), "application/json");

        [HttpPost("QuitarAsync")]
        public async Task<IActionResult> Quitar([FromBody] PlanQuitarDTO obj) => Content(await _docente.PlanQuitar(obj), "application/json");

        /// <summary>{ Grupo, Planes[] } de todo el grupo del horario (todas sus filas de horario).</summary>
        [HttpGet("GrupoAsync")]
        public async Task<IActionResult> Grupo(int horId, int? empId) => Content(await _docente.PlanGrupo(horId, empId), "application/json");

        /// <summary>Grupos de la misma materia a donde se puede copiar el plan.</summary>
        [HttpGet("DestinosAsync")]
        public async Task<IActionResult> Destinos(int horId, int? empId) => Content(await _docente.PlanDestinos(horId, empId), "application/json");

        /// <summary>Confirmar = false: vista previa por destino; true: copia. Responde { Ok, Copiadas, Omitidas, Reemplazadas }.</summary>
        [HttpPost("CopiarAsync")]
        public async Task<IActionResult> Copiar([FromBody] PlanCopiarDTO obj) => Content(await _docente.PlanCopiar(obj), "application/json");

        [HttpGet("ListAsync")]
        public async Task<IActionResult> List(int Hor_Id)
        {
            Answer answer = await _service.List(Hor_Id);
            return Ok(answer.Data);
        }

        [HttpGet("FindAsync")]
        public async Task<IActionResult> Find(int Pla_Id)
        {
            Answer answer = await _service.Find(Pla_Id);
            return Ok(answer.Data);
        }

        [HttpPost("CreateAsync")]
        public async Task<IActionResult> Create([FromBody] PlanClasesCreateRequest req)
        {
            Answer answer = await _service.Insert(req.Hor_Id, req.Pla_Semana, req.Pla_Tema,
                req.Pla_Objetivos, req.Pla_Recursos, req.UsuarioRegistra);
            return Ok(answer);
        }

        [HttpPut("EditAsync")]
        public async Task<IActionResult> Edit([FromBody] PlanClasesEditRequest req)
        {
            Answer answer = await _service.Update(req.Pla_Id, req.Pla_Semana, req.Pla_Tema,
                req.Pla_Objetivos, req.Pla_Recursos, req.Pla_Estado, req.UsuarioModifica);
            return Ok(answer);
        }

        [HttpPost("DeleteAsync")]
        public async Task<IActionResult> Delete([FromBody] PlanClasesDeleteRequest req)
        {
            Answer answer = await _service.Delete(req.Pla_Id, req.UsuarioModifica);
            return Ok(answer);
        }
    }

    public class PlanClasesDeleteRequest
    {
        public int Pla_Id        { get; set; }
        public int UsuarioModifica { get; set; }
    }

    public class PlanClasesCreateRequest
    {
        public int    Hor_Id          { get; set; }
        public short  Pla_Semana      { get; set; }
        public string Pla_Tema        { get; set; }
        public string Pla_Objetivos   { get; set; }
        public string Pla_Recursos    { get; set; }
        public int    UsuarioRegistra  { get; set; }
    }

    public class PlanClasesEditRequest
    {
        public int    Pla_Id          { get; set; }
        public short  Pla_Semana      { get; set; }
        public string Pla_Tema        { get; set; }
        public string Pla_Objetivos   { get; set; }
        public string Pla_Recursos    { get; set; }
        public string Pla_Estado      { get; set; }
        public int    UsuarioModifica  { get; set; }
    }
}
