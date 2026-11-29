using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>Grupos y actividades: grupos del año, miembros y elegibilidad (script 097).</summary>
    public interface IGruposActividadesRepository
    {
        Task<Answer> Anios();
        Task<Answer> Empleados();
        Task<Answer> List(int aniId, bool soloMios, string? tipo, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> Find(int gruId, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> Miembros(int gruId, bool historial, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
        Task<Answer> BuscarAlumnos(int gruId, string texto, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos);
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
