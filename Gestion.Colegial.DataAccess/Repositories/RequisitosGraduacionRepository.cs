using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>
    /// Requisitos de graduación por carrera (script 096). Las escrituras devuelven una fila (Id, Mensaje),
    /// por eso usan Search; si el procedimiento lanza un error de validación (THROW 50096), Search lo deja
    /// en Answer.
    /// </summary>
    public class RequisitosGraduacionRepository : RepositoryBase, IRequisitosGraduacionRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Booleano(string nombre, bool valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Boolean, Value = valor };

        private static SqlParameter Decimal(string nombre, decimal? valor, byte precision) =>
            new SqlParameter() { ParameterName = nombre, SqlDbType = SqlDbType.Decimal, Precision = precision, Scale = 2, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        private static SqlParameter Fecha(string nombre, DateTime? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Date, Value = (object?)valor?.Date ?? DBNull.Value };

        private static SqlParameter[] ConEditor(GraduacionAccionDTO obj, params SqlParameter[] p)
        {
            var lista = new List<SqlParameter>(p) { Entero("@Usuario", obj.Usuario), Booleano("@PuedeEditar", obj.PuedeEditar) };
            return lista.ToArray();
        }

        private static SqlParameter[] ConAvance(GraduacionAccionDTO obj, params SqlParameter[] p)
        {
            var lista = new List<SqlParameter>(p) { Entero("@Usuario", obj.Usuario), Booleano("@PuedeAvance", obj.PuedeAvance) };
            return lista.ToArray();
        }

        private Task<Answer> Escribir(string sp, SqlParameter[] p) => Search<PR_Graduacion_EscrituraResult>(sp, p);

        public Task<Answer> Planes() =>
            Read<PR_Graduacion_PlanResult>("app.PR_Graduacion_Planes", Array.Empty<SqlParameter>());

        public Task<Answer> PlanNodos(int pgrId) =>
            Read<PR_Graduacion_PlanResult>("app.PR_Graduacion_PlanNodos", new[] { Entero("@Pgr_Id", pgrId) });

        public Task<Answer> PlanRequisitos(int pgrId) =>
            Read<PR_Graduacion_RequisitoResult>("app.PR_Graduacion_PlanRequisitos", new[] { Entero("@Pgr_Id", pgrId) });

        public Task<Answer> Conceptos() =>
            Read<PR_Graduacion_ConceptoResult>("app.PR_Graduacion_Conceptos", Array.Empty<SqlParameter>());

        public Task<Answer> Opciones(string tipo, int? curId, int? cunId) =>
            Read<PR_Graduacion_OpcionResult>("app.PR_Graduacion_Opciones",
                new[] { Texto("@Tipo", tipo), Entero("@Cur_Id", curId), Entero("@Cun_Id", cunId) });

        public Task<Answer> Avance(int? curId, int? cunId, int? secId, bool soloCandidatos, int? aluId) =>
            Read<PR_Graduacion_AvanceResult>("app.PR_Graduacion_Avance", new[]
            {
                Entero("@Cur_Id", curId), Entero("@Cun_Id", cunId), Entero("@Sec_Id", secId),
                Booleano("@SoloCandidatos", soloCandidatos), Entero("@Alu_Id", aluId)
            });

        public Task<Answer> AvanceAlumno(int aluId) =>
            Read<PR_Graduacion_LineaResult>("app.PR_Graduacion_AvanceAlumno", new[] { Entero("@Alu_Id", aluId) });

        public Task<Answer> Horas(int aluId) =>
            Read<PR_Graduacion_HoraResult>("app.PR_Graduacion_Horas", new[] { Entero("@Alu_Id", aluId) });

        public Task<Answer> Historial(int? pgrId, int? aluId) =>
            Read<PR_Graduacion_HistorialResult>("app.PR_Graduacion_Historial", new[] { Entero("@Pgr_Id", pgrId), Entero("@Alu_Id", aluId) });

        public Task<Answer> Portal(int usuId, int aluId) =>
            Read<PR_Graduacion_LineaResult>("app.PR_Graduacion_Portal", new[] { Entero("@Usuario", usuId), Entero("@Alu_Id", aluId) });

        public Task<Answer> GuardarPlan(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_GuardarPlan", ConEditor(obj,
                Entero("@Pgr_Id", obj.Id),
                Entero("@PadreId", obj.PadreId),
                Entero("@Cur_Id", obj.Cur_Id),
                Texto("@Nombre", obj.Nombre),
                Texto("@Descripcion", obj.Descripcion),
                Texto("@Operador", obj.Operador ?? "todos"),
                Entero("@Cantidad", obj.Cantidad),
                Booleano("@UsaCreditos", obj.UsaCreditos),
                Entero("@CreditosRequeridos", obj.CreditosRequeridos),
                Booleano("@EsNegado", obj.EsNegado)));

        public Task<Answer> EstadoPlan(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_EstadoPlan", ConEditor(obj, Entero("@Pgr_Id", obj.Id), Booleano("@Activo", obj.Activo)));

        public Task<Answer> CopiarPlan(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_CopiarPlan", ConEditor(obj,
                Entero("@Pgr_Id", obj.Id), Entero("@Cur_Id", obj.Cur_Id), Texto("@Nombre", obj.Nombre)));

        public Task<Answer> EliminarPlan(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_EliminarPlan", ConEditor(obj, Entero("@Pgr_Id", obj.Id)));

        public Task<Answer> GuardarRequisito(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_GuardarRequisito", ConEditor(obj,
                Entero("@Rqg_Id", obj.Id),
                Entero("@Pgr_Id", obj.PadreId),
                Texto("@Tipo", obj.Tipo),
                Texto("@Descripcion", obj.Descripcion),
                Texto("@Materias", obj.Materias),
                Decimal("@NotaMinima", obj.NotaMinima, 5),
                Entero("@Chg_Id", obj.Chg_Id),
                Decimal("@Horas", obj.Horas, 7),
                Entero("@TDoc_Id", obj.TDoc_Id),
                Entero("@Creditos", obj.Creditos),
                Booleano("@EsObligatorio", obj.EsObligatorio),
                Booleano("@EsNegado", obj.EsNegado)));

        public Task<Answer> QuitarRequisito(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_QuitarRequisito", ConEditor(obj, Entero("@Rqg_Id", obj.Id)));

        public Task<Answer> GuardarConcepto(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_GuardarConcepto", ConEditor(obj,
                Entero("@Chg_Id", obj.Id), Texto("@Nombre", obj.Nombre), Booleano("@Activo", obj.Activo)));

        public Task<Answer> RegistrarHoras(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_RegistrarHoras", ConAvance(obj,
                Entero("@Alu_Id", obj.Alu_Id),
                Entero("@Chg_Id", obj.Chg_Id),
                Fecha("@Fecha", obj.Fecha),
                Decimal("@Horas", obj.Horas, 7),
                Texto("@Detalle", obj.Texto)));

        public Task<Answer> QuitarHoras(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_QuitarHoras", ConAvance(obj, Entero("@Hrg_Id", obj.Id)));

        public Task<Answer> MarcarCumplido(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_MarcarCumplido", ConAvance(obj,
                Entero("@Alu_Id", obj.Alu_Id),
                Entero("@Rqg_Id", obj.Rqg_Id),
                Booleano("@Cumplido", obj.Activo),
                Fecha("@Fecha", obj.Fecha),
                Texto("@Observacion", obj.Texto)));

        public Task<Answer> Eximir(GraduacionAccionDTO obj) =>
            Escribir("app.PR_Graduacion_Eximir", ConEditor(obj,
                Entero("@Alu_Id", obj.Alu_Id),
                Entero("@Rqg_Id", obj.Rqg_Id),
                Booleano("@Eximir", obj.Activo),
                Texto("@Motivo", obj.Texto)));
    }
}
