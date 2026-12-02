using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Requisitos de graduación por carrera (script 096).
    /// - Planes ("Planes de graduación"): lista, etapas, requisitos, tipos de horas e historial.
    /// - Edición ("Editar planes de graduación"): planes, etapas, requisitos, tipos de horas y exenciones.
    /// - Avance ("Avance de graduación" o "Graduación de Alumnos"): a quién le falta qué, avance de un
    ///   alumno y sus horas; registrar horas y marcar requisitos manuales pide "Avance de graduación".
    /// - Portal ("Portal de padres"): el avance de un hijo del usuario firmado.
    /// El usuario y los permisos de escritura los pone la API con el usuario firmado.
    /// Las escrituras responden { Ok, Id, Mensaje }.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario", "usuId")]
    [PermisoDelServidor(Editar, "PuedeEditar")]
    [PermisoDelServidor(Avance_, "PuedeAvance")]
    public class RequisitosGraduacionController : ControllerBase
    {
        private const string Ver = "Planes de graduación";
        private const string Editar = "Editar planes de graduación";
        private const string Avance_ = "Avance de graduación";
        private const string VerAvance = "Avance de graduación|Graduación de Alumnos";

        private readonly IRequisitosGraduacionService _service;

        public RequisitosGraduacionController(IRequisitosGraduacionService service)
        {
            _service = service;
        }

        private static object Lista(Answer answer) => answer.Access || answer.Data is string || answer.Data == null ? Array.Empty<object>() : answer.Data;

        private static object Respuesta(Answer answer, string general) =>
            answer.Access || answer.Data is not PR_Graduacion_EscrituraResult r
                ? new { Ok = false, Id = 0, Mensaje = answer.Message ?? general }
                : new { Ok = true, Id = r.Id, Mensaje = r.Mensaje };

        // ───────────── Lecturas ─────────────
        [HttpGet("PlanesAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Planes() => Ok(Lista(await _service.Planes()));

        [HttpGet("PlanNodosAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> PlanNodos(int id) => Ok(Lista(await _service.PlanNodos(id)));

        [HttpGet("PlanRequisitosAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> PlanRequisitos(int id) => Ok(Lista(await _service.PlanRequisitos(id)));

        [HttpGet("ConceptosAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Conceptos() => Ok(Lista(await _service.Conceptos()));

        [HttpGet("OpcionesAsync")]
        [RequierePantalla(Ver + "|" + VerAvance)]
        public async Task<IActionResult> Opciones(string tipo, int? curId, int? cunId) =>
            Ok(Lista(await _service.Opciones(tipo, curId, cunId)));

        [HttpGet("AvanceAsync")]
        [RequierePantalla(VerAvance)]
        public async Task<IActionResult> Avance(int? curId, int? cunId, int? secId, bool soloCandidatos = true, int? aluId = null) =>
            Ok(Lista(await _service.Avance(curId, cunId, secId, soloCandidatos, aluId)));

        [HttpGet("AvanceAlumnoAsync")]
        [RequierePantalla(VerAvance)]
        public async Task<IActionResult> AvanceAlumno(int aluId) => Ok(Lista(await _service.AvanceAlumno(aluId)));

        [HttpGet("HorasAsync")]
        [RequierePantalla(VerAvance)]
        public async Task<IActionResult> Horas(int aluId) => Ok(Lista(await _service.Horas(aluId)));

        [HttpGet("HistorialAsync")]
        [RequierePantalla(Ver + "|" + VerAvance)]
        public async Task<IActionResult> Historial(int? pgrId, int? aluId) => Ok(Lista(await _service.Historial(pgrId, aluId)));

        [HttpGet("PortalAsync")]
        [RequierePantalla("Portal de padres")]
        public async Task<IActionResult> Portal(int aluId, int? usuId) =>
            Ok(usuId is > 0 ? Lista(await _service.Portal(usuId.Value, aluId)) : Array.Empty<object>());

        // ───────────── Planes (Editar planes de graduación) ─────────────
        [HttpPost("GuardarPlanAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> GuardarPlan([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.GuardarPlan(obj), "No se pudo guardar el plan."));

        [HttpPost("EstadoPlanAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> EstadoPlan([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.EstadoPlan(obj), "No se pudo cambiar el estado."));

        [HttpPost("CopiarPlanAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> CopiarPlan([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.CopiarPlan(obj), "No se pudo copiar el plan."));

        [HttpPost("EliminarPlanAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> EliminarPlan([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.EliminarPlan(obj), "No se pudo quitar."));

        [HttpPost("GuardarRequisitoAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> GuardarRequisito([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.GuardarRequisito(obj), "No se pudo guardar el requisito."));

        [HttpPost("QuitarRequisitoAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> QuitarRequisito([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.QuitarRequisito(obj), "No se pudo quitar el requisito."));

        [HttpPost("GuardarConceptoAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> GuardarConcepto([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.GuardarConcepto(obj), "No se pudo guardar el tipo de horas."));

        [HttpPost("EximirAsync")]
        [RequierePantalla(Editar)]
        public async Task<IActionResult> Eximir([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.Eximir(obj), "No se pudo guardar la exención."));

        // ───────────── Avance (Avance de graduación) ─────────────
        [HttpPost("RegistrarHorasAsync")]
        [RequierePantalla(Avance_)]
        public async Task<IActionResult> RegistrarHoras([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.RegistrarHoras(obj), "No se pudieron registrar las horas."));

        [HttpPost("QuitarHorasAsync")]
        [RequierePantalla(Avance_)]
        public async Task<IActionResult> QuitarHoras([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.QuitarHoras(obj), "No se pudo quitar el registro."));

        [HttpPost("MarcarCumplidoAsync")]
        [RequierePantalla(Avance_)]
        public async Task<IActionResult> MarcarCumplido([FromBody] GraduacionAccionDTO obj) =>
            Ok(Respuesta(await _service.MarcarCumplido(obj), "No se pudo guardar la marca."));
    }
}
