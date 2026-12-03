using Gestion.Colegial.Entities;
using System.Threading.Tasks;

namespace Gestion.Colegial.Business.Interfaces
{
    public interface IComentariosBoletinService
    {
        Task<Answer> Banco(bool soloActivos);
        Task<Answer> Categorias();
        Task<Answer> CategoriaGuardar(int? ccaId, string? nombre, int orden, int usuId);
        Task<Answer> CategoriaEliminar(int ccaId, int usuId);
        Task<Answer> BancoGuardar(int? cboId, int ccaId, string? codigo, string? texto, bool esActivo, int usuId);
        Task<Answer> BancoEliminar(int cboId, int usuId);
        Task<Answer> Config();
        Task<Answer> ConfigGuardar(int maxCodigos, int usuId);
        Task<Answer> Materia(int horId, int pacId, int usuId);
        Task<Answer> Secciones(int usuId);
        Task<Answer> General(int seaId, int semId, int pacId, int usuId);
        Task<Answer> Guardar(int aluId, int? horId, int? seaId, int? semId, int pacId, string? codigos, string? texto, int usuId);
        Task<Answer> Alumno(int aluId, int anio);
        Task<Answer> Portal(int usuId, int aluId, int? anio);
    }
}
