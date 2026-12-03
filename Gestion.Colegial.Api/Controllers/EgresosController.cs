using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Gastos, depósitos al banco y presupuesto del año (espejo de Skuul: expenses, cash deposits, budgets y
    /// financial periods; script 095). Las escrituras reciben el usuario firmado y responden
    /// { Ok, Id, Estado, Mensaje, Confirmar }: Confirmar = true cuando el monto pasa del efectivo sin depositar
    /// y hay que volver a enviar con Confirmado = true.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
    public class EgresosController : ControllerBase
    {
        private readonly IEgresosService _service;

        public EgresosController(IEgresosService service)
        {
            _service = service;
        }

        /// <summary>Lista vacía en vez de "" cuando la lectura falla (el ADM espera un arreglo).</summary>
        private static object Lista(Answer answer) => answer.Access || answer.Data is string ? Array.Empty<object>() : answer.Data;

        private IActionResult Escritura(Answer answer, string general)
        {
            if (answer.Access || answer.Data is not PR_Egresos_EscrituraResult r)
                return Ok(new { Ok = false, Id = 0, Estado = (string?)null, Mensaje = answer.Message ?? general, Confirmar = false });
            if (r.Estado == "confirmar")
                return Ok(new { Ok = false, r.Id, r.Estado, Mensaje = r.Mensaje ?? general, Confirmar = true });
            return Ok(new { Ok = true, r.Id, r.Estado, Mensaje = (string?)null, Confirmar = false });
        }

        // ───────────── Lecturas ─────────────

        [HttpGet("CategoriasAsync")]
        [RequierePantalla("Gastos|Presupuesto")]
        public async Task<IActionResult> Categorias(int? anio) => Ok(Lista(await _service.Categorias(anio)));

        [HttpGet("GastosAsync")]
        [RequierePantalla("Gastos")]
        public async Task<IActionResult> Gastos(DateTime? desde, DateTime? hasta, int? cgaId, int? fpaId) =>
            Ok(Lista(await _service.Gastos(desde, hasta, cgaId, fpaId)));

        [HttpGet("ResumenGastosAsync")]
        [RequierePantalla("Gastos")]
        public async Task<IActionResult> ResumenGastos(DateTime? hoy)
        {
            Answer answer = await _service.ResumenGastos(hoy);
            return Ok(answer.Access ? null : answer.Data);
        }

        [HttpGet("HistorialAsync")]
        [RequierePantalla("Gastos|Depósitos al banco|Presupuesto")]
        public async Task<IActionResult> Historial(string entidad, int id) => Ok(Lista(await _service.Historial(entidad, id)));

        [HttpGet("GastosPorCategoriaAsync")]
        [RequierePantalla("Gastos")]
        public async Task<IActionResult> GastosPorCategoria(DateTime? desde, DateTime? hasta) =>
            Ok(Lista(await _service.GastosPorCategoria(desde, hasta)));

        [HttpGet("CuentasBancoAsync")]
        [RequierePantalla("Depósitos al banco")]
        public async Task<IActionResult> CuentasBanco() => Ok(Lista(await _service.CuentasBanco()));

        [HttpGet("DepositosAsync")]
        [RequierePantalla("Depósitos al banco")]
        public async Task<IActionResult> Depositos(DateTime? desde, DateTime? hasta, int? cbaId) =>
            Ok(Lista(await _service.Depositos(desde, hasta, cbaId)));

        [HttpGet("EfectivoAsync")]
        [RequierePantalla("Gastos|Depósitos al banco")]
        public async Task<IActionResult> Efectivo(DateTime? hoy)
        {
            Answer answer = await _service.Efectivo(hoy);
            return Ok(answer.Access ? null : answer.Data);
        }

        [HttpGet("ConciliacionAsync")]
        [RequierePantalla("Depósitos al banco")]
        public async Task<IActionResult> Conciliacion(DateTime? desde, DateTime? hasta, string? agrupar) =>
            Ok(Lista(await _service.Conciliacion(desde, hasta, agrupar)));

        [HttpGet("MesesAsync")]
        [RequierePantalla("Gastos|Depósitos al banco")]
        public async Task<IActionResult> Meses(int anio) => Ok(Lista(await _service.Meses(anio)));

        [HttpGet("PresupuestoAsync")]
        [RequierePantalla("Presupuesto")]
        public async Task<IActionResult> Presupuesto(int anio, int? trimestre) => Ok(Lista(await _service.Presupuesto(anio, trimestre)));

        /// <summary>Saldo inicial de efectivo vigente (sin datos si no se ha registrado).</summary>
        [HttpGet("SaldoInicialAsync")]
        [RequierePantalla("Gastos|Depósitos al banco")]
        public async Task<IActionResult> SaldoInicial()
        {
            Answer answer = await _service.SaldoInicial();
            return Ok(answer.Access || answer.Data is string ? null : answer.Data);
        }

        [HttpGet("IngresosEgresosAsync")]
        [RequierePantalla("Gastos|Analisis ingresos vs egresos|Estado de resultados mensual")]
        public async Task<IActionResult> IngresosEgresos(int anio) => Ok(Lista(await _service.IngresosEgresos(anio)));

        // ───────────── Escrituras ─────────────

        [HttpPost("GuardarCategoriaAsync")]
        [RequierePantalla("Registrar gastos")]
        public async Task<IActionResult> GuardarCategoria([FromBody] CategoriaGastoGuardarDTO obj) =>
            Escritura(await _service.GuardarCategoria(obj), "No se pudo guardar la categoría.");

        [HttpPost("GuardarGastoAsync")]
        [RequierePantalla("Registrar gastos")]
        public async Task<IActionResult> GuardarGasto([FromBody] GastoGuardarDTO obj) =>
            Escritura(await _service.GuardarGasto(obj), "No se pudo guardar el gasto.");

        [HttpPost("AnularGastoAsync")]
        [RequierePantalla("Registrar gastos")]
        public async Task<IActionResult> AnularGasto([FromBody] EgresoAnularDTO obj) =>
            Escritura(await _service.AnularGasto(obj), "No se pudo anular el gasto.");

        [HttpPost("GuardarCuentaBancoAsync")]
        [RequierePantalla("Administrar depósitos")]
        public async Task<IActionResult> GuardarCuentaBanco([FromBody] CuentaBancoGuardarDTO obj) =>
            Escritura(await _service.GuardarCuentaBanco(obj), "No se pudo guardar la cuenta.");

        [HttpPost("GuardarDepositoAsync")]
        [RequierePantalla("Registrar depósitos")]
        public async Task<IActionResult> GuardarDeposito([FromBody] DepositoGuardarDTO obj) =>
            Escritura(await _service.GuardarDeposito(obj), "No se pudo registrar el depósito.");

        [HttpPost("AnularDepositoAsync")]
        [RequierePantalla("Administrar depósitos")]
        public async Task<IActionResult> AnularDeposito([FromBody] EgresoAnularDTO obj) =>
            Escritura(await _service.AnularDeposito(obj), "No se pudo anular el depósito.");

        [HttpPost("GuardarSaldoInicialAsync")]
        [RequierePantalla("Registrar saldo inicial de efectivo")]
        public async Task<IActionResult> GuardarSaldoInicial([FromBody] SaldoInicialGuardarDTO obj) =>
            Escritura(await _service.GuardarSaldoInicial(obj), "No se pudo registrar el saldo inicial.");

        [HttpPost("AnularSaldoInicialAsync")]
        [RequierePantalla("Registrar saldo inicial de efectivo")]
        public async Task<IActionResult> AnularSaldoInicial([FromBody] EgresoAnularDTO obj) =>
            Escritura(await _service.AnularSaldoInicial(obj), "No se pudo anular el saldo inicial.");

        [HttpPost("GuardarPresupuestoAsync")]
        [RequierePantalla("Editar presupuesto")]
        public async Task<IActionResult> GuardarPresupuesto([FromBody] PresupuestoGuardarDTO obj) =>
            Escritura(await _service.GuardarPresupuesto(obj), "No se pudo guardar el presupuesto.");

        [HttpPost("QuitarPresupuestoAsync")]
        [RequierePantalla("Editar presupuesto")]
        public async Task<IActionResult> QuitarPresupuesto([FromBody] PresupuestoQuitarDTO obj) =>
            Escritura(await _service.QuitarPresupuesto(obj), "No se pudo quitar el monto del presupuesto.");

        [HttpPost("CambiarMesAsync")]
        [RequierePantalla("Cerrar mes contable")]
        public async Task<IActionResult> CambiarMes([FromBody] MesContableCambiarDTO obj) =>
            Escritura(await _service.CambiarMes(obj), "No se pudo cambiar el mes.");
    }
}
