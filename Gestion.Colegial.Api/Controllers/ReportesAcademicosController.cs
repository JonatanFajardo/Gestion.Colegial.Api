using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Reportes académicos para Dirección (solo lectura). Cada acción pide la pantalla donde vive su pestaña.
    /// Fechas en la URL como yyyy-MM-dd.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class ReportesAcademicosController : ControllerBase
    {
        private readonly IReportesAcademicosService _service;

        public ReportesAcademicosController(IReportesAcademicosService service)
        {
            _service = service;
        }

        /// <summary>Clases por día y si su docente pasó lista (lunes a viernes sin feriados ni cierres).</summary>
        [HttpGet]
        [Route("DocentesPaseListaAsync")]
        [RequierePantalla("Cumplimiento del pase de lista")]
        public async Task<IActionResult> DocentesPaseLista(DateTime desde, DateTime hasta, int? nivId = null, int? cunId = null,
                                                           int? seaId = null, int? empId = null, string? estado = null) =>
            Ok((await _service.DocentesPaseLista(desde, hasta, nivId, cunId, seaId, empId, estado)).Data);

        /// <summary>Una fila por docente: clases, cuántas pasaron lista y cuántas no.</summary>
        [HttpGet]
        [Route("DocentesResumenAsync")]
        [RequierePantalla("Cumplimiento del pase de lista")]
        public async Task<IActionResult> DocentesResumen(DateTime desde, DateTime hasta, int? nivId = null, int? cunId = null,
                                                         int? seaId = null, int? empId = null) =>
            Ok((await _service.DocentesResumen(desde, hasta, nivId, cunId, seaId, empId)).Data);

        [HttpGet]
        [Route("DocentesAsync")]
        [RequierePantalla("Cumplimiento del pase de lista")]
        public async Task<IActionResult> Docentes(int anio) => Ok((await _service.Docentes(anio)).Data);

        /// <summary>Secciones del año con su número de alumnos.</summary>
        [HttpGet]
        [Route("SeccionesAsync")]
        [RequierePantalla("Cumplimiento del pase de lista|Cuadro de honor|Boletín de calificaciones|Emitir boletines en lote|Cierre del año")]
        public async Task<IActionResult> Secciones(int aniId) => Ok((await _service.Secciones(aniId)).Data);

        [HttpGet]
        [Route("AlumnosSeccionAsync")]
        [RequierePantalla("Emitir boletines en lote|Boletín de calificaciones")]
        public async Task<IActionResult> AlumnosSeccion(int seaId) => Ok((await _service.AlumnosSeccion(seaId)).Data);

        [HttpGet]
        [Route("NotasRarasAsync")]
        [RequierePantalla("Cierre de parciales")]
        public async Task<IActionResult> NotasRaras(int anio, int semId, int pacId) =>
            Ok((await _service.NotasRaras(anio, semId, pacId)).Data);

        [HttpGet]
        [Route("RankingAsync")]
        [RequierePantalla("Cuadro de honor")]
        public async Task<IActionResult> Ranking(int anio, int? semId = null, int? pacId = null, int? nivId = null,
                                                 int? cunId = null, int? seaId = null) =>
            Ok((await _service.Ranking(anio, semId, pacId, nivId, cunId, seaId)).Data);

        [HttpGet]
        [Route("DesgloseAsync")]
        [RequierePantalla("Cuadro de honor")]
        public async Task<IActionResult> Desglose(int anio, int? semId = null, int? pacId = null, int? nivId = null,
                                                  int? cunId = null, int? seaId = null) =>
            Ok((await _service.Desglose(anio, semId, pacId, nivId, cunId, seaId)).Data);

        /// <summary>Informe de progreso: notas acumuladas hasta hoy y detalle de actividades por alumno y materia.</summary>
        [HttpGet]
        [Route("ProgresoAsync")]
        [RequierePantalla("Boletín de calificaciones")]
        public async Task<IActionResult> Progreso(int anio, int semId, int pacId, int seaId, int? aluId = null) =>
            Ok((await _service.Progreso(anio, semId, pacId, seaId, aluId)).Data);
    }
}
