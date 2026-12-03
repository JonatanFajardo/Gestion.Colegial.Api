using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>Cartas a padres: plantillas, destinatarios y registro de lo emitido (script 103).</summary>
    public interface ICartasPadresRepository
    {
        Task<Answer> Plantillas();
        Task<Answer> GuardarPlantilla(CartaPlantillaDTO obj);
        Task<Answer> EliminarPlantilla(CartaEliminarDTO obj);
        Task<Answer> Opciones(string tipo, int? padreId);
        Task<Answer> Destinatarios(int? nivId, int? cunId, int? secId, int? estId, bool soloConSaldo, string? buscar, string? aluIds, bool incluirSaldo);
        Task<Answer> Registrar(CartasRegistrarDTO obj, string cartasJson);
        Task<Answer> Historial(int? aluId);
        Task<Answer> Lote(Guid? lote, int? caeId, bool puedeVerSaldo);
    }
}
