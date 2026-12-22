using Gestion.Colegial.DataAccess.Interfaces.Finanzas;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs.finansas;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories.Finanzas
{
    /// <summary>
    /// Contabilidad (scripts 122-124): otros ingresos, pagos de nómina y datos para correos de cobro.
    /// Cada procedimiento devuelve una columna Json y valida con THROW 500xx (mensaje para el usuario).
    /// </summary>
    public class ContabilidadRepository : RepositoryBase, IContabilidadRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Dinero(string nombre, decimal? valor) =>
            new SqlParameter() { ParameterName = nombre, SqlDbType = SqlDbType.Decimal, Precision = 18, Scale = 2, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        private static SqlParameter Fecha(string nombre, DateTime? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Date, Value = valor.HasValue ? valor.Value.Date : DBNull.Value };

        private static SqlParameter Bit(string nombre, bool valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Boolean, Value = valor };

        private Task<Answer> Json(string procedimiento, params SqlParameter[] parametros) =>
            Search<PR_Json_Result>(procedimiento, parametros);

        public Task<Answer> OtrosIngresosListar(DateTime desde, DateTime hasta, int? categoriaId, int? formaPagoId) =>
            Json("finanza.PR_OtrosIngresos_Listar", Fecha("@Desde", desde), Fecha("@Hasta", hasta), Entero("@Cin_Id", categoriaId), Entero("@Fpa_Id", formaPagoId));

        public Task<Answer> OtroIngresoHistorial(int id) =>
            Json("finanza.PR_OtrosIngresos_Historial", Entero("@Oin_Id", id));

        public Task<Answer> CategoriasIngresoListar(int? anio) =>
            Json("finanza.PR_CategoriasIngreso_Listar", Entero("@Anio", anio));

        public Task<Answer> OtroIngresoGuardar(OtroIngresoGuardarDto o) =>
            Json("finanza.PR_OtrosIngresos_Guardar", Entero("@Oin_Id", o.Id), Entero("@Cin_Id", o.CategoriaId), Entero("@Fpa_Id", o.FormaPagoId),
                 Fecha("@Fecha", o.Fecha), Dinero("@Monto", o.Monto), Texto("@Descripcion", o.Descripcion), Texto("@Pagador", o.Pagador),
                 Texto("@Referencia", o.Referencia), Texto("@Nota", o.Nota), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> OtroIngresoAnular(OtroIngresoAnularDto o) =>
            Json("finanza.PR_OtrosIngresos_Anular", Entero("@Oin_Id", o.Id), Texto("@Motivo", o.Motivo), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> CategoriaIngresoGuardar(CategoriaIngresoGuardarDto o) =>
            Json("finanza.PR_CategoriasIngreso_Guardar", Entero("@Cin_Id", o.Id), Texto("@Nombre", o.Nombre), Texto("@Descripcion", o.Descripcion),
                 Bit("@EsActiva", o.EsActiva), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> NominaCerrar(NominaCerrarDto o)
        {
            string lineas = System.Text.Json.JsonSerializer.Serialize(
                o.Lineas.Select(l => new { l.EmpId, l.Nombre, l.Periodos, l.Bruto, l.Deducciones, l.Neto, l.Horas }));
            return Json("finanza.PR_NominaPlanilla_Cerrar", Entero("@Anio", o.Anio), Entero("@Semestre", o.Semestre), Entero("@Mes", o.Mes),
                        Texto("@Lineas", lineas), Texto("@Nota", o.Nota), Entero("@Usu_Id", o.UsuarioId));
        }

        public Task<Answer> NominaPlanilla(int anio, int semestre, int mes) =>
            Json("finanza.PR_NominaPlanilla_Obtener", Entero("@Anio", anio), Entero("@Semestre", semestre), Entero("@Mes", mes));

        public Task<Answer> NominaPlanillas(int anio) =>
            Json("finanza.PR_NominaPlanilla_Listar", Entero("@Anio", anio));

        public Task<Answer> NominaPagoRegistrar(NominaPagoRegistrarDto o) =>
            Json("finanza.PR_NominaPago_Registrar", Entero("@Npd_Id", o.DetalleId), Fecha("@Fecha", o.Fecha), Dinero("@Monto", o.Monto),
                 Entero("@Fpa_Id", o.FormaPagoId), Texto("@Referencia", o.Referencia), Texto("@Nota", o.Nota), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> NominaPagoLote(NominaPagoLoteDto o) =>
            Json("finanza.PR_NominaPago_RegistrarLote", Entero("@Npl_Id", o.PlanillaId), Fecha("@Fecha", o.Fecha), Entero("@Fpa_Id", o.FormaPagoId),
                 Texto("@Referencia", o.Referencia), Texto("@Detalles", o.Detalles == null || o.Detalles.Count == 0 ? null : string.Join(",", o.Detalles)),
                 Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> NominaPagoAnular(NominaPagoAnularDto o) =>
            Json("finanza.PR_NominaPago_Anular", Entero("@Npg_Id", o.PagoId), Texto("@Motivo", o.Motivo), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> NominaPagoHistorial(int? detalleId, int? empId, int? anio) =>
            Json("finanza.PR_NominaPago_Historial", Entero("@Npd_Id", detalleId), Entero("@Emp_Id", empId), Entero("@Anio", anio));

        public Task<Answer> NominaSaldos(int anio) =>
            Json("finanza.PR_Nomina_Saldos", Entero("@Anio", anio));

        public Task<Answer> DatosCorreoCobro(int alumnoId, int pagoId) =>
            Json("finanza.PR_Alumno_DatosCorreoCobro", Entero("@Alu_Id", alumnoId > 0 ? alumnoId : (int?)null), Entero("@Pag_Id", pagoId > 0 ? pagoId : (int?)null));
    }
}
