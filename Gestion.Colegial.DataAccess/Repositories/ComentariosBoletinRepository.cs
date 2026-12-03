using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using System;
using System.Data;
using System.Data.SqlClient;
using System.Threading.Tasks;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>Comentarios del docente en el boletín y su banco de códigos (script 102).</summary>
    public class ComentariosBoletinRepository : RepositoryBase, IComentariosBoletinRepository
    {
        private static SqlParameter Int(string nombre, int? valor) =>
            new SqlParameter { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter { ParameterName = nombre, DbType = DbType.String, Value = (object?)valor ?? DBNull.Value };

        public Task<Answer> Banco(bool soloActivos) =>
            SearchAll<ComentarioBancoResult>("app.PR_ComentariosBanco_List",
                new[] { new SqlParameter { ParameterName = "@SoloActivos", DbType = DbType.Boolean, Value = soloActivos } });

        public Task<Answer> Categorias() =>
            SearchAll<ComentarioCategoriaResult>("app.PR_ComentariosCategorias_List", Array.Empty<SqlParameter>());

        public Task<Answer> CategoriaGuardar(int? ccaId, string nombre, int orden, int usuId) =>
            Search<ComentarioEscrituraResult>("app.PR_ComentariosCategorias_Guardar",
                new[] { Int("@Cca_Id", ccaId), Texto("@Nombre", nombre), Int("@Orden", orden), Int("@Usu_Id", usuId) });

        public Task<Answer> CategoriaEliminar(int ccaId, int usuId) =>
            Search<ComentarioEscrituraResult>("app.PR_ComentariosCategorias_Eliminar",
                new[] { Int("@Cca_Id", ccaId), Int("@Usu_Id", usuId) });

        public Task<Answer> BancoGuardar(int? cboId, int ccaId, string codigo, string texto, bool esActivo, int usuId) =>
            Search<ComentarioEscrituraResult>("app.PR_ComentariosBanco_Guardar",
                new[]
                {
                    Int("@Cbo_Id", cboId), Int("@Cca_Id", ccaId),
                    new SqlParameter { ParameterName = "@Codigo", DbType = DbType.AnsiString, Value = (object?)codigo ?? DBNull.Value },
                    Texto("@Texto", texto),
                    new SqlParameter { ParameterName = "@EsActivo", DbType = DbType.Boolean, Value = esActivo },
                    Int("@Usu_Id", usuId)
                });

        public Task<Answer> BancoEliminar(int cboId, int usuId) =>
            Search<ComentarioEscrituraResult>("app.PR_ComentariosBanco_Eliminar",
                new[] { Int("@Cbo_Id", cboId), Int("@Usu_Id", usuId) });

        public Task<Answer> Config() =>
            Search<ComentarioConfigResult>("app.PR_ComentariosBoletin_Config", Array.Empty<SqlParameter>());

        public Task<Answer> ConfigGuardar(int maxCodigos, int usuId) =>
            Search<ComentarioEscrituraResult>("app.PR_ComentariosBoletin_ConfigGuardar",
                new[] { Int("@MaxCodigos", maxCodigos), Int("@Usu_Id", usuId) });

        public Task<Answer> Materia(int horId, int pacId, int usuId) =>
            SearchAll<ComentarioCapturaResult>("app.PR_ComentariosBoletin_Materia",
                new[] { Int("@Hor_Id", horId), Int("@Pac_Id", pacId), Int("@Usu_Id", usuId) });

        public Task<Answer> Secciones(int usuId) =>
            SearchAll<ComentarioSeccionResult>("app.PR_ComentariosBoletin_Secciones", new[] { Int("@Usu_Id", usuId) });

        public Task<Answer> General(int seaId, int semId, int pacId, int usuId) =>
            SearchAll<ComentarioCapturaResult>("app.PR_ComentariosBoletin_General",
                new[] { Int("@Sea_Id", seaId), Int("@Sem_Id", semId), Int("@Pac_Id", pacId), Int("@Usu_Id", usuId) });

        public Task<Answer> Guardar(int aluId, int? horId, int? seaId, int? semId, int pacId, string codigos, string texto, int usuId) =>
            Search<ComentarioEscrituraResult>("app.PR_ComentariosBoletin_Guardar",
                new[]
                {
                    Int("@Alu_Id", aluId), Int("@Hor_Id", horId), Int("@Sea_Id", seaId), Int("@Sem_Id", semId), Int("@Pac_Id", pacId),
                    new SqlParameter { ParameterName = "@Codigos", DbType = DbType.AnsiString, Value = (object?)codigos ?? DBNull.Value },
                    Texto("@Texto", texto), Int("@Usu_Id", usuId)
                });

        public Task<Answer> Alumno(int aluId, int anio) =>
            SearchAll<ComentarioAlumnoResult>("app.PR_ComentariosBoletin_Alumno",
                new[] { Int("@Alu_Id", aluId), Int("@Anio", anio), new SqlParameter { ParameterName = "@SoloPublicados", DbType = DbType.Boolean, Value = false } });

        public Task<Answer> Portal(int usuId, int aluId, int? anio) =>
            SearchAll<ComentarioAlumnoResult>("app.PR_Portal_ComentariosBoletin",
                new[] { Int("@Usu_Id", usuId), Int("@Alu_Id", aluId), Int("@Anio", anio) });
    }
}
