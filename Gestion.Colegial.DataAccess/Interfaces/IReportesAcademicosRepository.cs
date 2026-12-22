using Gestion.Colegial.Entities;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>Reportes académicos para Dirección (scripts 113 y 114). Solo lecturas.</summary>
    public interface IReportesAcademicosRepository
    {
        Task<Answer> DocentesPaseLista(DateTime desde, DateTime hasta, int? nivId, int? cunId, int? seaId, int? empId, string? estado);
        Task<Answer> DocentesResumen(DateTime desde, DateTime hasta, int? nivId, int? cunId, int? seaId, int? empId);
        Task<Answer> Docentes(int anio);
        Task<Answer> Secciones(int aniId);
        Task<Answer> AlumnosSeccion(int seaId);
        Task<Answer> NotasRaras(int anio, int semId, int pacId);
        Task<Answer> Ranking(int anio, int? semId, int? pacId, int? nivId, int? cunId, int? seaId);
        Task<Answer> Desglose(int anio, int? semId, int? pacId, int? nivId, int? cunId, int? seaId);
        Task<Answer> Progreso(int anio, int semId, int pacId, int seaId, int? aluId);
    }
}
