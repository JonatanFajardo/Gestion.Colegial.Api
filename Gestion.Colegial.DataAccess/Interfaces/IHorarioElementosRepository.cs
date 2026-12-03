using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>Elementos fijos del horario: recreos, almuerzo, formación, actos (script 100).</summary>
    public interface IHorarioElementosRepository
    {
        Task<Answer> List(int aniId);
        Task<Answer> Find(int helId);
        Task<Answer> Visor(int anio);
        Task<Answer> SeccionesVisor(int anio);
        Task<Answer> Opciones(string nivel, int? aniId, int? nivId, int? cunId, int? mdaId);
        Task<Answer> Afectadas(HorarioElementoGuardarDTO obj);
        Task<Answer> Choque(int cunId, int secId, int? mdaId, int anio, int diaId, int horaInicio, int horaFin);
        Task<Answer> Guardar(HorarioElementoGuardarDTO obj);
        Task<Answer> Eliminar(HorarioElementoEliminarDTO obj);
    }
}
