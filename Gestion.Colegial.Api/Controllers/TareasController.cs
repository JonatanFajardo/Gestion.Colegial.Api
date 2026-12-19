using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Microsoft.AspNetCore.Mvc;
using System;
using System.Threading.Tasks;
using Gestion.Colegial.Api.Seguridad;

namespace Gestion.Colegial.Api.Controllers
{
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "UsuarioRegistra", "UsuarioModifica", "Usuario")]
    [AlcanceEmpleado("Ver todas las tareas", "empId")]
    public class TareasController : ControllerBase
    {
        private readonly ITareasService _service;
        private readonly IDocenteCalendarioService _docente;
        public TareasController(ITareasService service, IDocenteCalendarioService docente) { _service = service; _docente = docente; }

        private ContentResult Json(string json) => Content(json, "application/json");

        // ───────── Tareas y entregas del docente (script 119) ─────────
        // empId: sin permiso "Ver todas las tareas" el servidor lo fija al empleado del usuario; con él, null = todos.

        /// <summary>Grupos (materia + sección) del docente en un año, para elegir dónde crear tareas.</summary>
        [HttpGet("GruposAsync")]
        public async Task<IActionResult> Grupos(int? empId, int? anio) => Json(await _docente.Grupos(empId, anio));

        /// <summary>Tareas de los grupos del docente con entregas, pendientes y bandera de vencida.</summary>
        [HttpGet("PanelAsync")]
        public async Task<IActionResult> Panel(int? empId, int? anio, int? horId) => Json(await _docente.TareasPanel(empId, anio, horId));

        /// <summary>Crea la misma tarea en varios grupos. Responde { Ok, Creadas, Tareas[] } o { Ok = false, Mensaje }.</summary>
        [HttpPost("CrearVariasAsync")]
        public async Task<IActionResult> CrearVarias([FromBody] TareaCrearDTO obj) => Json(await _docente.TareaCrear(obj));

        [HttpPost("ActualizarAsync")]
        public async Task<IActionResult> Actualizar([FromBody] TareaActualizarDTO obj) => Json(await _docente.TareaActualizar(obj));

        [HttpPost("QuitarAsync")]
        public async Task<IActionResult> Quitar([FromBody] TareaQuitarDTO obj) => Json(await _docente.TareaQuitar(obj));

        /// <summary>{ Ok }: la tarea es de ese docente (la usa el ADM para los adjuntos).</summary>
        [HttpGet("PerteneceAsync")]
        public async Task<IActionResult> Pertenece(int tarId, int? empId) => Json(await _docente.TareaPertenece(tarId, empId));

        /// <summary>Alumnos de la sección con estado (entregada / tarde / sin), fecha, nota y observación.</summary>
        [HttpGet("EntregasAsync")]
        public async Task<IActionResult> Entregas(int tarId, int? empId) => Json(await _docente.Entregas(tarId, empId));

        [HttpPost("GuardarEntregasAsync")]
        public async Task<IActionResult> GuardarEntregas([FromBody] EntregasGuardarDTO obj) => Json(await _docente.EntregasGuardar(obj));

        [HttpGet("ListAsync")]
        public async Task<IActionResult> List(int Hor_Id)
        {
            Answer answer = await _service.List(Hor_Id);
            return Ok(answer.Data);
        }

        [HttpGet("FindAsync")]
        public async Task<IActionResult> Find(int Tar_Id)
        {
            Answer answer = await _service.Find(Tar_Id);
            return Ok(answer.Data);
        }

        [HttpPost("CreateAsync")]
        public async Task<IActionResult> Create([FromBody] TareaCreateRequest req)
        {
            Answer answer = await _service.Insert(req.Hor_Id, req.Tar_Titulo, req.Tar_Descripcion,
                req.Tar_FechaEntrega, req.Tar_Punteo, req.UsuarioRegistra);
            return Ok(answer);
        }

        [HttpPut("EditAsync")]
        public async Task<IActionResult> Edit([FromBody] TareaEditRequest req)
        {
            Answer answer = await _service.Update(req.Tar_Id, req.Tar_Titulo, req.Tar_Descripcion,
                req.Tar_FechaEntrega, req.Tar_Punteo, req.Tar_Estado, req.UsuarioModifica);
            return Ok(answer);
        }

        [HttpPost("DeleteAsync")]
        public async Task<IActionResult> Delete([FromBody] TareaDeleteRequest req)
        {
            Answer answer = await _service.Delete(req.Tar_Id, req.UsuarioModifica);
            return Ok(answer);
        }
    }

    public class TareaDeleteRequest
    {
        public int Tar_Id        { get; set; }
        public int UsuarioModifica { get; set; }
    }

    public class TareaCreateRequest
    {
        public int      Hor_Id           { get; set; }
        public string   Tar_Titulo       { get; set; }
        public string   Tar_Descripcion  { get; set; }
        public DateTime Tar_FechaEntrega { get; set; }
        public decimal  Tar_Punteo       { get; set; }
        public int      UsuarioRegistra  { get; set; }
    }

    public class TareaEditRequest
    {
        public int      Tar_Id           { get; set; }
        public string   Tar_Titulo       { get; set; }
        public string   Tar_Descripcion  { get; set; }
        public DateTime Tar_FechaEntrega { get; set; }
        public decimal  Tar_Punteo       { get; set; }
        public string   Tar_Estado       { get; set; }
        public int      UsuarioModifica  { get; set; }
    }
}
