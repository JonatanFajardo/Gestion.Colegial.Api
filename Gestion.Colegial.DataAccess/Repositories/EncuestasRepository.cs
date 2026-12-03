using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;
using System.Text.Json;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>
    /// Encuestas para las familias (script 104). Las escrituras devuelven una fila, por eso usan Search:
    /// si el procedimiento lanza un error, Search lo deja en Answer y no lo relanza.
    /// </summary>
    public class EncuestasRepository : RepositoryBase, IEncuestasRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Bit(string nombre, bool valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Boolean, Value = valor };

        private static SqlParameter Fecha(string nombre, DateTime? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Date, Value = valor.HasValue ? valor.Value.Date : DBNull.Value };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        private static SqlParameter Json(string nombre, string valor) =>
            new SqlParameter() { ParameterName = nombre, SqlDbType = SqlDbType.NVarChar, Size = -1, Value = valor };

        private Task<Answer> Escribir(string procedimiento, params SqlParameter[] parametros) =>
            Search<PR_Encuestas_EscrituraResult>(procedimiento, parametros);

        public async Task<Answer> Opciones(string tipo, int? padre) =>
            await Read<PR_Encuestas_OpcionResult>("app.PR_Encuestas_Opciones", new[] { Texto("@Tipo", tipo), Entero("@Padre", padre) });

        public async Task<Answer> Lista() =>
            await Read<PR_Encuestas_ListResult>("app.PR_Encuestas_List", Array.Empty<SqlParameter>());

        public async Task<Answer> Find(int id) =>
            await Search<PR_Encuestas_FindResult>("app.PR_Encuestas_Find", new[] { Entero("@Enq_Id", id) });

        public async Task<Answer> Preguntas(int id) =>
            await Read<PR_Encuestas_PreguntasResult>("app.PR_Encuestas_Preguntas", new[] { Entero("@Enq_Id", id) });

        public async Task<Answer> Resultados(int id) =>
            await Read<PR_Encuestas_ResultadosResult>("app.PR_Encuestas_Resultados", new[] { Entero("@Enq_Id", id) });

        public async Task<Answer> Seguimiento(int id) =>
            await Read<PR_Encuestas_SeguimientoResult>("app.PR_Encuestas_Seguimiento", new[] { Entero("@Enq_Id", id) });

        public Task<Answer> Guardar(EncuestaGuardarDTO obj)
        {
            var preguntas = (obj.Preguntas ?? new List<EncuestaPreguntaDTO>()).Select(p => new
            {
                texto = p.Texto ?? "",
                multiple = p.Multiple ? 1 : 0,
                opciones = (p.Opciones ?? new List<string>()).Select(o => o ?? "").ToList()
            });
            return Escribir("app.PR_Encuestas_Guardar",
                Entero("@Enq_Id", obj.Enq_Id is > 0 ? obj.Enq_Id : null), Texto("@Titulo", obj.Titulo), Texto("@Descripcion", obj.Descripcion),
                Texto("@Tipo", obj.Tipo ?? "general"), Entero("@NivId", obj.NivId), Entero("@CunId", obj.CunId), Entero("@SecId", obj.SecId),
                Fecha("@FechaInicio", obj.FechaInicio), Fecha("@FechaCierre", obj.FechaCierre),
                Bit("@PorHijo", obj.PorHijo), Bit("@MostrarResultados", obj.MostrarResultados),
                Json("@Preguntas", JsonSerializer.Serialize(preguntas)), Entero("@Usuario", obj.Usuario));
        }

        public Task<Answer> Cerrar(EncuestaIdDTO obj) =>
            Escribir("app.PR_Encuestas_Cerrar", Entero("@Enq_Id", obj.Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> Reabrir(EncuestaIdDTO obj) =>
            Escribir("app.PR_Encuestas_Reabrir", Entero("@Enq_Id", obj.Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> Eliminar(EncuestaIdDTO obj) =>
            Escribir("app.PR_Encuestas_Eliminar", Entero("@Enq_Id", obj.Id), Entero("@Usuario", obj.Usuario));

        public async Task<Answer> PortalLista(int usuId, int? aluId, bool incluirSilenciados) =>
            await Read<PR_Portal_EncuestasResult>("app.PR_Portal_Encuestas",
                new[] { Entero("@Usu_Id", usuId), Entero("@Alu_Id", aluId), Bit("@IncluirSilenciados", incluirSilenciados) });

        public async Task<Answer> PortalDetalle(int usuId, int enqId, int? aluId) =>
            await Read<PR_Portal_EncuestaDetalleResult>("app.PR_Portal_EncuestaDetalle",
                new[] { Entero("@Usu_Id", usuId), Entero("@Enq_Id", enqId), Entero("@Alu_Id", aluId) });

        public Task<Answer> PortalResponder(EncuestaResponderDTO obj)
        {
            var respuestas = (obj.Respuestas ?? new List<EncuestaRespuestaItemDTO>()).Select(r => new { p = r.Pregunta, o = r.Opcion });
            return Escribir("app.PR_Portal_EncuestaResponder",
                Entero("@Usu_Id", obj.Usuario), Entero("@Enq_Id", obj.Enq_Id), Entero("@Alu_Id", obj.Alu_Id),
                Json("@Respuestas", JsonSerializer.Serialize(respuestas)));
        }
    }
}
