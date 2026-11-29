using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using System;
using System.Threading.Tasks;

namespace Gestion.Colegial.Business.Services
{
    public class PreferenciasAvisosService : IPreferenciasAvisosService
    {
        private readonly IPreferenciasAvisosRepository _r;
        public PreferenciasAvisosService(IPreferenciasAvisosRepository r) { _r = r; }

        private async Task<Answer> Wrap(Task<Answer> t, string msg = null)
        {
            Answer a = await t;
            try { if (a.Access) { a.Message = MessageShow.Error; Logs.Error(a); } else if (msg != null) a.Message = msg; return a; }
            catch (Exception e) { a.Access = true; a.Message = MessageShow.Error; a.Incidents(e); Logs.Error(a); return a; }
        }

        public Task<Answer> List(int usuId) => Wrap(_r.List(usuId));
        public Task<Answer> Guardar(int usuId, string silenciados) => Wrap(_r.Guardar(usuId, silenciados), MessageShow.SuccessSave);
        public Task<Answer> Resumen() => Wrap(_r.Resumen());
    }
}
