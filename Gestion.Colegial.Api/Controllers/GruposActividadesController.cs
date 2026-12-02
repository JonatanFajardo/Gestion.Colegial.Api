using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Grupos y actividades (script 097, espejo de Skuul "cohorts" y de RosarioSIS "Eligibility"):
    /// grupos del año, miembros y elegibilidad. El usuario (usuId / UsuId), el empleado (empId / EmpId) y
    /// las banderas de permiso las pone el servidor con el usuario firmado; el procedimiento vuelve a
    /// validar el alcance (el docente responsable ve y gestiona solo sus grupos; los restringidos solo
    /// los ve quien tiene "Ver grupos restringidos" o es su responsable).
    /// Las escrituras responden { Ok, Id, Estado, Omitidos, Mensaje }.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "usuId")]
    [DatoDelServidor(DatoUsuario.Empleado, "empId")]
    [PermisoDelServidor("Editar grupos y actividades", "puedeEditar")]
    [PermisoDelServidor("Gestionar miembros de grupos", "puedeMiembros")]
    [PermisoDelServidor("Ver grupos restringidos", "verRestringidos")]
    public class GruposActividadesController : ControllerBase
    {
        private const string Pantalla = "Grupos y actividades";

        private readonly IGruposActividadesService _service;

        public GruposActividadesController(IGruposActividadesService service)
        {
            _service = service;
        }

        private static object Lista(Answer answer) => answer.Access || answer.Data is string || answer.Data == null ? Array.Empty<object>() : answer.Data;

        private static IActionResult Escritura(ControllerBase c, Answer answer, string general)
        {
            if (answer.Access || answer.Data is not PR_Grupos_EscrituraResult r)
                return c.Ok(new { Ok = false, Id = 0, Estado = (string?)null, Omitidos = (int?)null, Mensaje = answer.Message ?? general });
            return c.Ok(new { Ok = true, r.Id, r.Estado, r.Omitidos, Mensaje = (string?)null });
        }

        [HttpGet("AniosAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Anios() => Ok(Lista(await _service.Anios()));

        [HttpGet("EmpleadosAsync")]
        [RequierePantalla("Editar grupos y actividades")]
        public async Task<IActionResult> Empleados() => Ok(Lista(await _service.Empleados()));

        [HttpGet("ListAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> List(int aniId, bool soloMios, string? tipo, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            Ok(Lista(await _service.List(aniId, soloMios, tipo, empId, puedeEditar, puedeMiembros, verRestringidos)));

        [HttpGet("FindAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Find(int value, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos)
        {
            Answer answer = await _service.Find(value, empId, puedeEditar, puedeMiembros, verRestringidos);
            return Ok(answer.Access || answer.Data is string ? null : answer.Data);
        }

        [HttpGet("MiembrosAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Miembros(int value, bool historial, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            Ok(Lista(await _service.Miembros(value, historial, empId, puedeEditar, puedeMiembros, verRestringidos)));

        [HttpGet("BuscarAlumnosAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> BuscarAlumnos(int value, string? texto, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            Ok(Lista(await _service.BuscarAlumnos(value, texto, empId, puedeEditar, puedeMiembros, verRestringidos)));

        /// <summary>Grupos de un alumno para su ficha: cada quien ve solo los grupos de su alcance.</summary>
        [HttpGet("DeAlumnoAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> DeAlumno(int value, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            Ok(Lista(await _service.DeAlumno(value, empId, puedeEditar, puedeMiembros, verRestringidos)));

        /// <summary>Actividades de un hijo para el portal de padres (el procedimiento exige que sea hijo del usuario).</summary>
        [HttpGet("PortalAsync")]
        [RequierePantalla("Portal de padres")]
        public async Task<IActionResult> Portal(int? usuId, int value) =>
            Ok(Lista(await _service.Portal(usuId ?? 0, value)));

        [HttpPost("GuardarAsync")]
        [RequierePantalla("Editar grupos y actividades")]
        public async Task<IActionResult> Guardar([FromBody] GrupoGuardarDTO obj) =>
            Escritura(this, await _service.Guardar(obj), "No se pudo guardar el grupo.");

        [HttpPost("EliminarAsync")]
        [RequierePantalla("Editar grupos y actividades")]
        public async Task<IActionResult> Eliminar([FromBody] GrupoEliminarDTO obj) =>
            Escritura(this, await _service.Eliminar(obj), "No se pudo borrar el grupo.");

        [HttpPost("CopiarAsync")]
        [RequierePantalla("Editar grupos y actividades")]
        public async Task<IActionResult> Copiar([FromBody] GrupoCopiarDTO obj) =>
            Escritura(this, await _service.Copiar(obj), "No se pudieron copiar los grupos.");

        [HttpPost("AgregarMiembroAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> AgregarMiembro([FromBody] GrupoMiembroAgregarDTO obj) =>
            Escritura(this, await _service.AgregarMiembro(obj), "No se pudo agregar al alumno.");

        [HttpPost("CambiarPapelAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> CambiarPapel([FromBody] GrupoMiembroPapelDTO obj) =>
            Escritura(this, await _service.CambiarPapel(obj), "No se pudo cambiar el papel.");

        [HttpPost("QuitarMiembroAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> QuitarMiembro([FromBody] GrupoMiembroQuitarDTO obj) =>
            Escritura(this, await _service.QuitarMiembro(obj), "No se pudo quitar al alumno.");
    }
}
