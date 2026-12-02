using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;
using System.Threading.Tasks;

namespace Gestion.Colegial.DataAccess.Repositories
{
    public class PreferenciasAvisosRepository : RepositoryBase, IPreferenciasAvisosRepository
    {
        public async Task<Answer> List(int usuId)
        {
            const string sql = "app.PR_PreferenciasAviso_List";
            SqlParameter[] parameters =
            {
                new SqlParameter { ParameterName = "@Usu_Id", DbType = DbType.Int32, Value = usuId },
            };
            return await SearchAll<PreferenciaAvisoResult>(sql, parameters);
        }

        public async Task<Answer> Guardar(int usuId, string silenciados)
        {
            const string sql = "app.PR_PreferenciasAviso_Guardar";
            SqlParameter[] parameters =
            {
                new SqlParameter { ParameterName = "@Usu_Id",      DbType = DbType.Int32,      Value = usuId },
                new SqlParameter { ParameterName = "@Silenciados", DbType = DbType.AnsiString, Value = silenciados ?? "" },
            };
            return await Search<PreferenciaAvisoGuardadoResult>(sql, parameters);
        }

        public async Task<Answer> Resumen()
        {
            const string sql = "app.PR_PreferenciasAviso_Resumen";
            SqlParameter[] parameters = { };
            return await SearchAll<PreferenciaAvisoResumenResult>(sql, parameters);
        }
    }
}
