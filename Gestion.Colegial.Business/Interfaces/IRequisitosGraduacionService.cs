using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Interfaces
{
    /// <summary>Requisitos de graduación por carrera: planes, avance por alumno, horas, marcas y exenciones.</summary>
    public interface IRequisitosGraduacionService
    {
        Task<Answer> Planes();
        Task<Answer> PlanNodos(int pgrId);
        Task<Answer> PlanRequisitos(int pgrId);
        Task<Answer> Conceptos();
        Task<Answer> Opciones(string tipo, int? curId, int? cunId);
        Task<Answer> Avance(int? curId, int? cunId, int? secId, bool soloCandidatos, int? aluId);
        Task<Answer> AvanceAlumno(int aluId);
        Task<Answer> Horas(int aluId);
        Task<Answer> Historial(int? pgrId, int? aluId);
        Task<Answer> Portal(int usuId, int aluId);
        Task<Answer> GuardarPlan(GraduacionAccionDTO obj);
        Task<Answer> EstadoPlan(GraduacionAccionDTO obj);
        Task<Answer> CopiarPlan(GraduacionAccionDTO obj);
        Task<Answer> EliminarPlan(GraduacionAccionDTO obj);
        Task<Answer> GuardarRequisito(GraduacionAccionDTO obj);
        Task<Answer> QuitarRequisito(GraduacionAccionDTO obj);
        Task<Answer> GuardarConcepto(GraduacionAccionDTO obj);
        Task<Answer> RegistrarHoras(GraduacionAccionDTO obj);
        Task<Answer> QuitarHoras(GraduacionAccionDTO obj);
        Task<Answer> MarcarCumplido(GraduacionAccionDTO obj);
        Task<Answer> Eximir(GraduacionAccionDTO obj);
    }
}
