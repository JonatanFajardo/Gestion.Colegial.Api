using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using Gestion.Colegial.Entities.DTOs;
using System;
using System.Data;
using System.Data.SqlClient;
using System.Threading.Tasks;

namespace Gestion.Colegial.DataAccess.Repositories
{
    public class CentroAnunciosRepository : RepositoryBase, ICentroAnunciosRepository
    {
        public async Task<Answer> List()
        {
            const string sql = "app.PR_CentroAnuncios_List";
            SqlParameter[] parameters = { };
            return await SearchAll<CentroAnunciosResult>(sql, parameters);
        }

        public async Task<Answer> Insert(string Anu_Titulo, string Anu_Contenido, DateTime? Anu_FechaExpiracion, int UsuarioRegistra,
            string Anu_Publico, int? Anu_NivId, int? Anu_CunId, int? Anu_SecId, string Anu_Tipo = "general", bool Anu_EsUrgente = false, int? Anu_GruId = null, AlcanceGrupos? alcance = null)
        {
            const string sql = "app.PR_CentroAnuncios_Insert";
            SqlParameter[] parameters =
            {
                new SqlParameter { ParameterName = "@Anu_Titulo",           DbType = DbType.String,     Value = Anu_Titulo },
                new SqlParameter { ParameterName = "@Anu_Contenido",        DbType = DbType.String,     Value = Anu_Contenido },
                new SqlParameter { ParameterName = "@Anu_FechaExpiracion",  DbType = DbType.Date,       Value = (object)Anu_FechaExpiracion ?? DBNull.Value },
                new SqlParameter { ParameterName = "@Anu_UsuarioRegistra",  DbType = DbType.Int32,      Value = UsuarioRegistra },
                new SqlParameter { ParameterName = "@Anu_Publico",          DbType = DbType.AnsiString, Value = Anu_Publico },
                new SqlParameter { ParameterName = "@Anu_NivId",            DbType = DbType.Int32,      Value = (object)Anu_NivId ?? DBNull.Value },
                new SqlParameter { ParameterName = "@Anu_CunId",            DbType = DbType.Int32,      Value = (object)Anu_CunId ?? DBNull.Value },
                new SqlParameter { ParameterName = "@Anu_SecId",            DbType = DbType.Int32,      Value = (object)Anu_SecId ?? DBNull.Value },
                new SqlParameter { ParameterName = "@Anu_Tipo",             DbType = DbType.AnsiString, Value = Anu_Tipo ?? "general" },
                new SqlParameter { ParameterName = "@Anu_EsUrgente",        DbType = DbType.Boolean,    Value = Anu_EsUrgente },
                new SqlParameter { ParameterName = "@Anu_GruId",            DbType = DbType.Int32,      Value = (object?)Anu_GruId ?? DBNull.Value },
                new SqlParameter { ParameterName = "@EmpId",                DbType = DbType.Int32,      Value = (object?)alcance?.EmpId ?? DBNull.Value },
                new SqlParameter { ParameterName = "@PuedeEditar",          DbType = DbType.Boolean,    Value = alcance?.PuedeEditar ?? false },
                new SqlParameter { ParameterName = "@PuedeMiembros",        DbType = DbType.Boolean,    Value = alcance?.PuedeMiembros ?? false },
                new SqlParameter { ParameterName = "@VerRestringidos",      DbType = DbType.Boolean,    Value = alcance?.VerRestringidos ?? false },
            };
            return await Search<CentroAnunciosInsertResult>(sql, parameters);
        }

        public async Task<Answer> Opciones(string tipo, int? padre, AlcanceGrupos? alcance = null)
        {
            const string sql = "app.PR_CentroAnuncios_Opciones";
            SqlParameter[] parameters =
            {
                new SqlParameter { ParameterName = "@Tipo",  DbType = DbType.AnsiString, Value = tipo },
                new SqlParameter { ParameterName = "@Padre", DbType = DbType.Int32,      Value = (object)padre ?? DBNull.Value },
                new SqlParameter { ParameterName = "@EmpId",           DbType = DbType.Int32,   Value = (object?)alcance?.EmpId ?? DBNull.Value },
                new SqlParameter { ParameterName = "@PuedeEditar",     DbType = DbType.Boolean, Value = alcance?.PuedeEditar ?? false },
                new SqlParameter { ParameterName = "@PuedeMiembros",   DbType = DbType.Boolean, Value = alcance?.PuedeMiembros ?? false },
                new SqlParameter { ParameterName = "@VerRestringidos", DbType = DbType.Boolean, Value = alcance?.VerRestringidos ?? false },
            };
            return await SearchAll<CentroAnunciosOpcionResult>(sql, parameters);
        }

        // Solo lo dirigido a familias que aplique a algún hijo del encargado de este usuario
        public async Task<Answer> ParaFamilia(int usuId, bool incluirSilenciados = false)
        {
            const string sql = "app.PR_Portal_Anuncios";
            SqlParameter[] parameters =
            {
                new SqlParameter { ParameterName = "@Usu_Id", DbType = DbType.Int32, Value = usuId },
                new SqlParameter { ParameterName = "@IncluirSilenciados", DbType = DbType.Boolean, Value = incluirSilenciados },
            };
            return await SearchAll<CentroAnunciosResult>(sql, parameters);
        }

        public async Task<Answer> Delete(int Anu_Id, int UsuarioModifica)
        {
            const string sql = "app.PR_CentroAnuncios_Delete";
            SqlParameter[] parameters =
            {
                new SqlParameter { ParameterName = "@Anu_Id",         DbType = DbType.Int32, Value = Anu_Id },
                new SqlParameter { ParameterName = "@Anu_UsuarioModifica", DbType = DbType.Int32, Value = UsuarioModifica },
            };
            return await Delete(sql, parameters);
        }
    }
}
