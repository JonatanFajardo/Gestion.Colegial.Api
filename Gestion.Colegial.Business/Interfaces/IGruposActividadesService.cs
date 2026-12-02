using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Interfaces
{
    /// <summary>Grupos y actividades (espejo de Skuul "cohorts" y de RosarioSIS "Eligibility").</summary>
    public interface IGruposActividadesService
    {
        Task<Answer> Anios();
        Task<Answer> Empleados();
        Task<Answer> List(int aniId, bool soloMios, string? tipo, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> Find(int gruId, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> Miembros(int gruId, bool historial, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> BuscarAlumnos(int gruId, string? texto, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> DeAlumno(int aluId, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> Portal(int usuId, int aluId);
        Task<Answer> Guardar(GrupoGuardarDTO obj);
        Task<Answer> Eliminar(GrupoEliminarDTO obj);
        Task<Answer> Copiar(GrupoCopiarDTO obj);
        Task<Answer> AgregarMiembro(GrupoMiembroAgregarDTO obj);
        Task<Answer> CambiarPapel(GrupoMiembroPapelDTO obj);
        Task<Answer> QuitarMiembro(GrupoMiembroQuitarDTO obj);
    }
}
