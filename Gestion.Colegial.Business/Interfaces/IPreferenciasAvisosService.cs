using Gestion.Colegial.Entities;
using System.Threading.Tasks;

namespace Gestion.Colegial.Business.Interfaces
{
    public interface IPreferenciasAvisosService
    {
        Task<Answer> List(int usuId);
        Task<Answer> Guardar(int usuId, string silenciados);
        Task<Answer> Resumen();
    }
}
