using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities;
using System;
using System.Threading.Tasks;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    public interface ICentroAnunciosRepository
    {
        Task<Answer> List();
        Task<Answer> Insert(string Anu_Titulo, string Anu_Contenido, DateTime? Anu_FechaExpiracion, int UsuarioRegistra, string Anu_Publico, int? Anu_NivId, int? Anu_CunId, int? Anu_SecId, string Anu_Tipo = "general", bool Anu_EsUrgente = false, int? Anu_GruId = null, AlcanceGrupos? alcance = null);
        Task<Answer> Opciones(string tipo, int? padre, AlcanceGrupos? alcance = null);
        Task<Answer> ParaFamilia(int usuId, bool incluirSilenciados = false);
        Task<Answer> Delete(int Anu_Id, int UsuarioModifica);
    }
}
