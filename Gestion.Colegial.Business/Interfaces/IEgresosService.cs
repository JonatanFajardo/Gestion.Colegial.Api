using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Interfaces
{
    /// <summary>Gastos, depósitos al banco y presupuesto (espejo de Skuul: expenses, cash deposits, budgets, financial periods).</summary>
    public interface IEgresosService
    {
        Task<Answer> Categorias(int? anio);
        Task<Answer> Gastos(DateTime? desde, DateTime? hasta, int? cgaId, int? fpaId);
        Task<Answer> ResumenGastos(DateTime? hoy);
        Task<Answer> Historial(string? entidad, int id);
        Task<Answer> GastosPorCategoria(DateTime? desde, DateTime? hasta);
        Task<Answer> CuentasBanco();
        Task<Answer> Depositos(DateTime? desde, DateTime? hasta, int? cbaId);
        Task<Answer> Efectivo(DateTime? hoy);
        Task<Answer> Conciliacion(DateTime? desde, DateTime? hasta, string? agrupar);
        Task<Answer> Meses(int anio);
        Task<Answer> Presupuesto(int anio, int? trimestre = null);
        Task<Answer> SaldoInicial();
        Task<Answer> GuardarSaldoInicial(SaldoInicialGuardarDTO obj);
        Task<Answer> AnularSaldoInicial(EgresoAnularDTO obj);
        Task<Answer> IngresosEgresos(int anio);

        Task<Answer> GuardarCategoria(CategoriaGastoGuardarDTO obj);
        Task<Answer> GuardarGasto(GastoGuardarDTO obj);
        Task<Answer> AnularGasto(EgresoAnularDTO obj);
        Task<Answer> GuardarCuentaBanco(CuentaBancoGuardarDTO obj);
        Task<Answer> GuardarDeposito(DepositoGuardarDTO obj);
        Task<Answer> AnularDeposito(EgresoAnularDTO obj);
        Task<Answer> GuardarPresupuesto(PresupuestoGuardarDTO obj);
        Task<Answer> QuitarPresupuesto(PresupuestoQuitarDTO obj);
        Task<Answer> CambiarMes(MesContableCambiarDTO obj);
    }
}
