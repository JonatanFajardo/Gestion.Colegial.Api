using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>Carnets y etiquetas para imprimir (script 105). Solo lectura.</summary>
    public class CarnetsRepository : RepositoryBase, ICarnetsRepository
    {
        public async Task<Answer> Alumnos(int? aniId, string? ids)
        {
            SqlParameter[] p =
            {
                new SqlParameter() { ParameterName = "@Ani_Id", DbType = DbType.Int32, Value = (object?)aniId ?? DBNull.Value },
                new SqlParameter() { ParameterName = "@Ids", DbType = DbType.String, Value = string.IsNullOrWhiteSpace(ids) ? DBNull.Value : ids.Trim() }
            };
            return await Read<PR_Carnets_AlumnosResult>("app.PR_Carnets_Alumnos", p);
        }
    }
}
