using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Recuperaciones registradas por el docente (script 107, sobre el cierre del año del script 090).
    /// El usuario y el empleado los pone el servidor con el usuario firmado; el procedimiento revisa que
    /// la materia sea de las clases del docente, que el año esté en «Cerrando» y que la decisión del
    /// alumno no esté confirmada. Dirección sigue corrigiendo desde «Cierre del año».
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [RequierePantalla("Registrar recuperaciones")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
    [DatoDelServidor(DatoUsuario.Empleado, "empId", "Emp_Id")]
    public class RecuperacionesDocenteController : ControllerBase
    {
        private readonly ICierreAnioService _service;

        public RecuperacionesDocenteController(ICierreAnioService service)
        {
            _service = service;
        }

        [HttpGet]
        [Route("ListAsync")]
        public async Task<IActionResult> List(int? empId)
        {
            Answer answer = await _service.RecuperacionesDocente(empId ?? 0);
            return Ok(answer.Access || answer.Data is string ? Array.Empty<object>() : answer.Data);
        }

        [HttpPost]
        [Route("GuardarAsync")]
        public async Task<IActionResult> Guardar([FromBody] CierreAnioAccionDTO obj)
        {
            Answer answer = await _service.RecuperacionDocente(obj);
            return Ok(answer.Access || answer.Data is string
                ? new { Ok = false, Mensaje = answer.Message ?? "No se pudo guardar la nota de recuperación.", Datos = (object?)null }
                : new { Ok = true, Mensaje = (string?)null, Datos = answer.Data });
        }
    }
}
