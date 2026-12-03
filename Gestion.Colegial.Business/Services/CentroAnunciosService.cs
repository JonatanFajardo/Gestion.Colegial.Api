using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using System;
using System.Threading.Tasks;

namespace Gestion.Colegial.Business.Services
{
    public class CentroAnunciosService : ICentroAnunciosService
    {
        private readonly ICentroAnunciosRepository _r;
        public CentroAnunciosService(ICentroAnunciosRepository r) { _r = r; }

        private async Task<Answer> Wrap(Task<Answer> t, string msg = null)
        {
            Answer a = await t;
            try { if (a.Access) { a.Message = MessageShow.Error; Logs.Error(a); } else if (msg != null) a.Message = msg; return a; }
            catch (Exception e) { a.Access = true; a.Message = MessageShow.Error; a.Incidents(e); Logs.Error(a); return a; }
        }

        public Task<Answer> List() => Wrap(_r.List());
        public async Task<Answer> Insert(string Anu_Titulo, string Anu_Contenido, DateTime? Anu_FechaExpiracion, int UsuarioRegistra,
            string Anu_Publico, int? Anu_NivId, int? Anu_CunId, int? Anu_SecId, string Anu_Tipo = "general", bool Anu_EsUrgente = false, int? Anu_GruId = null, AlcanceGrupos? alcance = null)
        {
            Anu_Publico = (Anu_Publico ?? "personal").Trim().ToLowerInvariant();
            if (Anu_Publico != "todos" && Anu_Publico != "personal" && Anu_Publico != "familias" && Anu_Publico != "grupo")
                return new Answer { Access = true, Message = "El público del anuncio no es válido." };
            if (Anu_Publico == "grupo" && (Anu_GruId == null || Anu_GruId <= 0))
                return new Answer { Access = true, Message = "Elija el grupo al que va dirigido el anuncio." };
            if (Anu_Publico != "grupo") Anu_GruId = null;
            if (Anu_Publico != "familias") { Anu_NivId = null; Anu_CunId = null; Anu_SecId = null; }
            else if ((Anu_SecId.HasValue && !Anu_CunId.HasValue) || (Anu_CunId.HasValue && !Anu_NivId.HasValue))
                return new Answer { Access = true, Message = "Elija el público en orden: nivel, grado y sección." };
            Answer respuesta = await _r.Insert(Anu_Titulo, Anu_Contenido, Anu_FechaExpiracion, UsuarioRegistra, Anu_Publico, Anu_NivId, Anu_CunId, Anu_SecId, (Anu_Tipo ?? "general").Trim().ToLowerInvariant(), Anu_EsUrgente, Anu_GruId, alcance);
            if (respuesta.Access)
            {
                // Un error de validación del procedimiento (THROW 50000-50099) llega tal cual: por ejemplo, el grupo sin miembros.
                string validacion = EventosCalendarioService.MensajeDeValidacionSql(respuesta);
                if (validacion == null) Logs.Error(respuesta);
                respuesta.Message = validacion ?? MessageShow.Error;
            }
            else respuesta.Message = MessageShow.SuccessSave;
            return respuesta;
        }

        public Task<Answer> Opciones(string tipo, int? padre, AlcanceGrupos? alcance = null)
            => Wrap(_r.Opciones(tipo, padre, alcance));

        public Task<Answer> ParaFamilia(int usuId, bool incluirSilenciados = false)
            => Wrap(_r.ParaFamilia(usuId, incluirSilenciados));
        public Task<Answer> Delete(int Anu_Id, int UsuarioModifica)
            => Wrap(_r.Delete(Anu_Id, UsuarioModifica), MessageShow.SuccessDelete);
    }
}
