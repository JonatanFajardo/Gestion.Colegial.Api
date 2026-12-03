using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Carnets y etiquetas para imprimir (espejo de RosarioSIS "Student Labels" y Skuul "print profile").
    /// Solo lectura: los datos de los alumnos que la pantalla arma en hojas de impresión.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class CarnetsController : ControllerBase
    {
        private readonly ICarnetsService _service;

        public CarnetsController(ICarnetsService service)
        {
            _service = service;
        }

        /// <summary>
        /// Sin ids: los alumnos matriculados en el año (el activo si no se indica). Con ids (números separados
        /// por coma): esos alumnos. La pantalla de carnets y la ficha imprimible del alumno lo usan.
        /// </summary>
        [HttpGet]
        [Route("AlumnosAsync")]
        [RequierePantalla("Carnets y etiquetas|Listado de alumnos")]
        public async Task<IActionResult> Alumnos(int? aniId = null, string? ids = null)
        {
            Answer answer = await _service.Alumnos(aniId, ids);
            return Ok(answer.Data);
        }
    }
}
