using Gestion.Colegial.DataAccess.Interfaces.Finanzas;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs.finansas;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories.Finanzas
{
    /// <summary>
    /// Caja y cobros (scripts 116-118): reparto de abonos, pagos masivos, cargos a un grupo,
    /// estados de cuenta en lote, planes de pago y promesas. Cada procedimiento devuelve una columna Json.
    /// Los procedimientos validan y lanzan THROW 500xx con el mensaje para el usuario.
    /// </summary>
    public class CajaCobrosRepository : RepositoryBase, ICajaCobrosRepository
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

        private static SqlParameter Lista(string nombre, IEnumerable<int>? ids) =>
            Texto(nombre, ids == null ? null : string.Join(",", ids));

        private Task<Answer> Json(string procedimiento, params SqlParameter[] parametros) =>
            Search<PR_Json_Result>(procedimiento, parametros);

        public Task<Answer> PrevisualizarAbono(int alumnoId, decimal monto) =>
            Json("finanza.PR_Pagos_PrevisualizarAbono", Entero("@Alu_Id", alumnoId), Dinero("@Monto", monto));

        public Task<Answer> AudienciaOpciones(int? nivelId, int? gradoId) =>
            Json("finanza.PR_Caja_AudienciaOpciones", Entero("@Niv_Id", nivelId), Entero("@Cun_Id", gradoId));

        public Task<Answer> PagosMasivosPrevisualizar(PagoMasivoPrevisualizarDto o) =>
            Json("finanza.PR_PagosMasivos_Previsualizar", Entero("@Niv_Id", o.NivelId), Entero("@Cun_Id", o.GradoId), Entero("@Sec_Id", o.SeccionId),
                 Texto("@Modo", o.Modo), Dinero("@Monto", o.Monto), Bit("@SoloConDeuda", o.SoloConDeuda));

        public Task<Answer> PagosMasivosAplicar(PagoMasivoAplicarDto o) =>
            Json("finanza.PR_PagosMasivos_Aplicar", Lista("@Alumnos", o.Alumnos), Texto("@Modo", o.Modo), Dinero("@Monto", o.Monto),
                 Entero("@Fpa_Id", o.FormaPagoId), Texto("@Tipo", o.Tipo), Texto("@Descripcion", o.Descripcion),
                 Texto("@Referencia", o.Referencia), Texto("@Filtro", o.Filtro), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> PagosMasivosListar() => Json("finanza.PR_PagosMasivos_Listar");

        public Task<Answer> CargosMasivosPrevisualizar(CargoMasivoPrevisualizarDto o) =>
            Json("finanza.PR_CargosMasivos_Previsualizar", Entero("@Niv_Id", o.NivelId), Entero("@Cun_Id", o.GradoId), Entero("@Sec_Id", o.SeccionId),
                 Entero("@Cpa_Id", o.ConceptoId), Dinero("@Monto", o.Monto), Fecha("@FechaVencimiento", o.FechaVencimiento));

        public Task<Answer> CargosMasivosGenerar(CargoMasivoGenerarDto o) =>
            Json("finanza.PR_CargosMasivos_Generar", Lista("@Alumnos", o.Alumnos), Entero("@Cpa_Id", o.ConceptoId), Dinero("@Monto", o.Monto),
                 Fecha("@FechaVencimiento", o.FechaVencimiento), Texto("@Comentario", o.Comentario), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> EstadoCuentaLote(EstadoCuentaLoteDto o) =>
            Json("finanza.PR_EstadoCuenta_Lote", Lista("@Alumnos", o.Alumnos), Entero("@Niv_Id", o.NivelId), Entero("@Cun_Id", o.GradoId),
                 Entero("@Sec_Id", o.SeccionId), Texto("@Modo", o.Modo), Bit("@SoloResumen", o.SoloResumen));

        public Task<Answer> PlanesListar(int? alumnoId) => Json("finanza.PR_PlanesPago_Listar", Entero("@Alu_Id", alumnoId));

        public Task<Answer> PlanCrear(PlanPagoCrearDto o)
        {
            string cuotas = System.Text.Json.JsonSerializer.Serialize(
                o.Cuotas.Select(c => new { Fecha = c.Fecha.ToString("yyyy-MM-dd"), Monto = c.Monto }));
            return Json("finanza.PR_PlanesPago_Crear", Entero("@Alu_Id", o.AlumnoId), Texto("@Cuotas", cuotas),
                        Texto("@Notas", o.Notas), Entero("@Usu_Id", o.UsuarioId));
        }

        public Task<Answer> PlanCancelar(PlanPagoCancelarDto o) =>
            Json("finanza.PR_PlanesPago_Cancelar", Entero("@Plp_Id", o.PlanId), Texto("@Motivo", o.Motivo), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> PromesasListar(int? alumnoId) => Json("finanza.PR_Promesas_Listar", Entero("@Alu_Id", alumnoId));

        public Task<Answer> PromesaCrear(PromesaPagoCrearDto o) =>
            Json("finanza.PR_Promesas_Crear", Entero("@Alu_Id", o.AlumnoId), Fecha("@Fecha", o.Fecha), Dinero("@Monto", o.Monto),
                 Texto("@Nota", o.Nota), Entero("@Usu_Id", o.UsuarioId));

        public Task<Answer> PromesaCancelar(PromesaPagoCancelarDto o) =>
            Json("finanza.PR_Promesas_Cancelar", Entero("@Prm_Id", o.PromesaId), Texto("@Motivo", o.Motivo), Entero("@Usu_Id", o.UsuarioId));
    }
}
