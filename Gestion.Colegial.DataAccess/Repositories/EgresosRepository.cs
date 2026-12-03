using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>
    /// Gastos, depósitos al banco, presupuesto y meses contables (script 095). Las escrituras devuelven
    /// una fila { Id, Estado, Mensaje } y usan Search: un THROW del procedimiento queda en Answer.
    /// </summary>
    public class EgresosRepository : RepositoryBase, IEgresosRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Booleano(string nombre, bool valor) =>
            new SqlParameter { ParameterName = nombre, DbType = DbType.Boolean, Value = valor };

        private static SqlParameter Fecha(string nombre, DateTime? valor) =>
            new SqlParameter { ParameterName = nombre, DbType = DbType.Date, Value = valor.HasValue ? valor.Value.Date : DBNull.Value };

        private static SqlParameter Dinero(string nombre, decimal valor) =>
            new SqlParameter { ParameterName = nombre, SqlDbType = SqlDbType.Decimal, Precision = 18, Scale = 2, Value = valor };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        private Task<Answer> Escribir(string sp, params SqlParameter[] p) => Search<PR_Egresos_EscrituraResult>(sp, p);

        // ── Lecturas ──
        public Task<Answer> Categorias(int anio) =>
            Read<PR_CategoriasGasto_ListarResult>("finanza.PR_CategoriasGasto_Listar", new[] { Entero("@Anio", anio) });

        public Task<Answer> Gastos(DateTime desde, DateTime hasta, int? cgaId, int? fpaId) =>
            Read<PR_Gastos_ListarResult>("finanza.PR_Gastos_Listar",
                new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta), Entero("@Cga_Id", cgaId), Entero("@Fpa_Id", fpaId) });

        public Task<Answer> ResumenGastos(DateTime hoy) =>
            Search<PR_Gastos_ResumenResult>("finanza.PR_Gastos_Resumen", new[] { Fecha("@Hoy", hoy) });

        public Task<Answer> Historial(string entidad, int id) =>
            Read<PR_EgresosHistorial_ListarResult>("finanza.PR_EgresosHistorial_Listar",
                new[] { new SqlParameter { ParameterName = "@Entidad", DbType = DbType.AnsiString, Value = entidad }, Entero("@EntidadId", id) });

        public Task<Answer> GastosPorCategoria(DateTime desde, DateTime hasta) =>
            Read<PR_Gastos_PorCategoriaResult>("finanza.PR_Gastos_PorCategoria", new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta) });

        public Task<Answer> CuentasBanco() =>
            Read<PR_CuentasBanco_ListarResult>("finanza.PR_CuentasBanco_Listar", Array.Empty<SqlParameter>());

        public Task<Answer> Depositos(DateTime desde, DateTime hasta, int? cbaId) =>
            Read<PR_Depositos_ListarResult>("finanza.PR_Depositos_Listar",
                new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta), Entero("@Cba_Id", cbaId) });

        public Task<Answer> Efectivo(DateTime hoy) =>
            Search<PR_Depositos_EfectivoResult>("finanza.PR_Depositos_Efectivo", new[] { Fecha("@Hoy", hoy) });

        public Task<Answer> Conciliacion(DateTime desde, DateTime hasta, string agrupar) =>
            Read<PR_Depositos_ConciliacionResult>("finanza.PR_Depositos_Conciliacion",
                new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta), new SqlParameter { ParameterName = "@Agrupar", DbType = DbType.AnsiString, Value = agrupar } });

        public Task<Answer> Meses(int anio) =>
            Read<PR_MesesContables_ListarResult>("finanza.PR_MesesContables_Listar", new[] { Entero("@Anio", anio) });

        public Task<Answer> Presupuesto(int anio, int? trimestre = null) =>
            Read<PR_Presupuesto_EjecucionResult>("finanza.PR_Presupuesto_Ejecucion", new[] { Entero("@Anio", anio), Entero("@Trimestre", trimestre) });

        public Task<Answer> SaldoInicial() =>
            Search<PR_SaldoInicialEfectivoResult>("finanza.PR_SaldoInicialEfectivo_Obtener", Array.Empty<SqlParameter>());

        public Task<Answer> GuardarSaldoInicial(SaldoInicialGuardarDTO o) =>
            Escribir("finanza.PR_SaldoInicialEfectivo_Guardar", Fecha("@Fecha", o.Fecha), Dinero("@Monto", o.Monto), Texto("@Motivo", o.Motivo), Entero("@Usuario", o.Usuario));

        public Task<Answer> AnularSaldoInicial(EgresoAnularDTO o) =>
            Escribir("finanza.PR_SaldoInicialEfectivo_Anular", Texto("@Motivo", o.Motivo), Entero("@Usuario", o.Usuario));

        public Task<Answer> IngresosEgresos(int anio) =>
            Read<PR_Finanza_IngresosEgresosResult>("finanza.PR_Finanza_IngresosEgresos", new[] { Entero("@Anio", anio) });

        // ── Escrituras ──
        public Task<Answer> GuardarCategoria(CategoriaGastoGuardarDTO o) =>
            Escribir("finanza.PR_CategoriasGasto_Guardar", Entero("@Cga_Id", o.Cga_Id), Texto("@Codigo", o.Cga_Codigo), Texto("@Nombre", o.Cga_Nombre),
                Texto("@Descripcion", o.Cga_Descripcion), Booleano("@EsActiva", o.Cga_EsActiva), Entero("@Usuario", o.Usuario));

        public Task<Answer> GuardarGasto(GastoGuardarDTO o) =>
            Escribir("finanza.PR_Gastos_Guardar", Entero("@Gas_Id", o.Gas_Id), Entero("@Cga_Id", o.Cga_Id), Entero("@Fpa_Id", o.Fpa_Id),
                Fecha("@Fecha", o.Gas_Fecha), Dinero("@Monto", o.Gas_Monto), Texto("@Descripcion", o.Gas_Descripcion),
                Texto("@Proveedor", o.Gas_Proveedor), Texto("@Factura", o.Gas_Factura), Texto("@Referencia", o.Gas_Referencia),
                Texto("@Nota", o.Gas_Nota), Booleano("@Confirmado", o.Confirmado), Entero("@Usuario", o.Usuario));

        public Task<Answer> AnularGasto(EgresoAnularDTO o) =>
            Escribir("finanza.PR_Gastos_Anular", Entero("@Gas_Id", o.Id), Texto("@Motivo", o.Motivo), Entero("@Usuario", o.Usuario));

        public Task<Answer> GuardarCuentaBanco(CuentaBancoGuardarDTO o) =>
            Escribir("finanza.PR_CuentasBanco_Guardar", Entero("@Cba_Id", o.Cba_Id), Texto("@Banco", o.Cba_Banco), Texto("@Numero", o.Cba_Numero),
                Texto("@Nombre", o.Cba_Nombre), Booleano("@EsActiva", o.Cba_EsActiva), Entero("@Usuario", o.Usuario));

        public Task<Answer> GuardarDeposito(DepositoGuardarDTO o) =>
            Escribir("finanza.PR_Depositos_Guardar", Entero("@Cba_Id", o.Cba_Id), Fecha("@Fecha", o.Dep_Fecha), Dinero("@Monto", o.Dep_Monto),
                Texto("@Referencia", o.Dep_Referencia), Texto("@Nota", o.Dep_Nota), Booleano("@Confirmado", o.Confirmado), Entero("@Usuario", o.Usuario));

        public Task<Answer> AnularDeposito(EgresoAnularDTO o) =>
            Escribir("finanza.PR_Depositos_Anular", Entero("@Dep_Id", o.Id), Texto("@Motivo", o.Motivo), Entero("@Usuario", o.Usuario));

        public Task<Answer> GuardarPresupuesto(PresupuestoGuardarDTO o) =>
            Escribir("finanza.PR_Presupuesto_Guardar", Entero("@Anio", o.Anio),
                new SqlParameter { ParameterName = "@Tipo", DbType = DbType.AnsiStringFixedLength, Size = 1, Value = (object?)o.Tipo ?? DBNull.Value },
                Entero("@RefId", o.RefId), Dinero("@Monto", o.Monto), Texto("@Nota", o.Nota), Entero("@Usuario", o.Usuario),
                Entero("@Trimestre", o.Trimestre));

        public Task<Answer> QuitarPresupuesto(PresupuestoQuitarDTO o) =>
            Escribir("finanza.PR_Presupuesto_Quitar", Entero("@Pre_Id", o.Pre_Id), Entero("@Usuario", o.Usuario));

        public Task<Answer> CambiarMes(MesContableCambiarDTO o) =>
            Escribir("finanza.PR_MesesContables_Cambiar", Entero("@Anio", o.Anio), Entero("@Mes", o.Mes), Booleano("@Cerrar", o.Cerrar),
                Texto("@Motivo", o.Motivo), Entero("@Usuario", o.Usuario));
    }
}
