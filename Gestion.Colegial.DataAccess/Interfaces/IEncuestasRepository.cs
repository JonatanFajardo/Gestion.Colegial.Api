using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>Encuestas para las familias (script 104).</summary>
    public interface IEncuestasRepository
    {
        Task<Answer> Opciones(string tipo, int? padre);
        Task<Answer> Lista();
        Task<Answer> Find(int id);
        Task<Answer> Preguntas(int id);
        Task<Answer> Resultados(int id);
        Task<Answer> Seguimiento(int id);
        Task<Answer> Guardar(EncuestaGuardarDTO obj);
        Task<Answer> Cerrar(EncuestaIdDTO obj);
        Task<Answer> Reabrir(EncuestaIdDTO obj);
        Task<Answer> Eliminar(EncuestaIdDTO obj);
        Task<Answer> PortalLista(int usuId, int? aluId, bool incluirSilenciados);
        Task<Answer> PortalDetalle(int usuId, int enqId, int? aluId);
        Task<Answer> PortalResponder(EncuestaResponderDTO obj);
    }
}
