using Gestion.Colegial.Entities;

namespace Gestion.Colegial.Business.Interfaces
{
    public interface ICarnetsService
    {
        Task<Answer> Alumnos(int? aniId, string? ids);
    }
}
