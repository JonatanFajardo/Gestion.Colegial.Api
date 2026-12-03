using Gestion.Colegial.Entities;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>Carnets y etiquetas para imprimir (script 105).</summary>
    public interface ICarnetsRepository
    {
        Task<Answer> Alumnos(int? aniId, string? ids);
    }
}
