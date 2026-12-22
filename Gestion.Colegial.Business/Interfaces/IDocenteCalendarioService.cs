using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Interfaces
{
    /// <summary>Tareas y entregas, plan de clases, series del calendario y reportes de sustituciones (scripts 119-121). Todo responde JSON.</summary>
    public interface IDocenteCalendarioService
    {
        // Tareas
        Task<string> Grupos(int? empId, int? anio);
        Task<string> TareasPanel(int? empId, int? anio, int? horId);
        Task<string> TareaCrear(TareaCrearDTO obj);
        Task<string> TareaActualizar(TareaActualizarDTO obj);
        Task<string> TareaQuitar(TareaQuitarDTO obj);
        Task<string> TareaPertenece(int tarId, int? empId);
        Task<string> Entregas(int tarId, int? empId);
        Task<string> EntregasGuardar(EntregasGuardarDTO obj);
        // Plan de clases
        Task<string> PlanGrupos(int? empId, int? anio);
        Task<string> PlanGrupo(int horId, int? empId);
        Task<string> PlanGuardar(PlanGuardarDTO obj);
        Task<string> PlanQuitar(PlanQuitarDTO obj);
        Task<string> PlanDestinos(int horId, int? empId);
        Task<string> PlanCopiar(PlanCopiarDTO obj);
        // Calendario
        Task<string> SerieGuardar(EventoSerieGuardarDTO obj);
        Task<string> SerieInfo(int eveId);
        Task<string> SeriePublicar(EventoSerieAccionDTO obj);
        Task<string> SerieEliminar(EventoSerieAccionDTO obj);
        // Sustituciones
        Task<string> SustitucionesReporte(DateTime desde, DateTime hasta, int? empId);
        Task<string> SustitucionesHorasPorDocente(DateTime desde, DateTime hasta, int? empId);
    }
}
