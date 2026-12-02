using Gestion.Colegial.Entities;
using System.Threading.Tasks;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    public interface IPreferenciasAvisosRepository
    {
        Task<Answer> List(int usuId);
        Task<Answer> Guardar(int usuId, string silenciados);
        Task<Answer> Resumen();
    }
}
