using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Gastos, depósitos al banco y presupuesto (espejo de Skuul). La contadora anota lo que sale, cuadra el
    /// efectivo cobrado con lo depositado y compara contra el presupuesto del año. Las reglas (fecha no futura,
    /// mes cerrado, referencia obligatoria, confirmación sobre el efectivo) las aplica el procedimiento; aquí
    /// se repiten las de forma para responder antes.
    /// </summary>
    public class EgresosService : IEgresosService
    {
        private readonly IEgresosRepository _repository;

        public EgresosService(IEgresosRepository repository)
        {
            _repository = repository;
        }

        private static readonly string[] Entidades = { "gasto", "deposito", "presupuesto", "mes", "categoria", "cuenta", "saldoinicial" };

        private static Answer Revisar(Answer answer)
        {
            if (answer.Access)
            {
                answer.Message = MessageShow.Error;
                Logs.Error(answer);
            }
            return answer;
        }

        private static Answer Rechazo(string mensaje) => new Answer { Access = true, Message = mensaje, Data = "" };

        private static Answer Vacia() => new Answer { Access = false, Data = new List<object>() };

        /// <summary>Un error de validación del procedimiento (THROW 50000-50099) llega tal cual; otro se registra y se generaliza.</summary>
        private static Answer Escritura(Answer answer, string general)
        {
            if (answer.Access)
            {
                string? validacion = EventosCalendarioService.MensajeDeValidacionSql(answer);
                if (validacion == null) Logs.Error(answer);
                answer.Message = validacion ?? general;
            }
            return answer;
        }

        private static bool FechaValida(DateTime? f) => f.HasValue && f.Value.Year >= 2000 && f.Value.Year <= 2100;
        private static bool AnioValido(int a) => a >= 2000 && a <= 2100;
        private static bool Rango(DateTime? d, DateTime? h, int maxDias) =>
            FechaValida(d) && FechaValida(h) && h!.Value >= d!.Value && (h.Value - d.Value).TotalDays <= maxDias;
        private static bool Largo(string? texto, int max) => (texto ?? "").Trim().Length > max;
        private static DateTime Hoy(DateTime? hoy) => FechaValida(hoy) ? hoy!.Value.Date : DateTime.UtcNow.AddHours(-6).Date;

        // ── Lecturas ──
        public async Task<Answer> Categorias(int? anio) =>
            Revisar(await _repository.Categorias(anio.HasValue && AnioValido(anio.Value) ? anio.Value : Hoy(null).Year));

        public async Task<Answer> Gastos(DateTime? desde, DateTime? hasta, int? cgaId, int? fpaId) =>
            Rango(desde, hasta, 3700) ? Revisar(await _repository.Gastos(desde!.Value, hasta!.Value, cgaId > 0 ? cgaId : null, fpaId > 0 ? fpaId : null)) : Vacia();

        public async Task<Answer> ResumenGastos(DateTime? hoy) => Revisar(await _repository.ResumenGastos(Hoy(hoy)));

        public async Task<Answer> Historial(string? entidad, int id) =>
            id > 0 && entidad != null && Entidades.Contains(entidad) ? Revisar(await _repository.Historial(entidad, id)) : Vacia();

        public async Task<Answer> GastosPorCategoria(DateTime? desde, DateTime? hasta) =>
            Rango(desde, hasta, 3700) ? Revisar(await _repository.GastosPorCategoria(desde!.Value, hasta!.Value)) : Vacia();

        public async Task<Answer> CuentasBanco() => Revisar(await _repository.CuentasBanco());

        public async Task<Answer> Depositos(DateTime? desde, DateTime? hasta, int? cbaId) =>
            Rango(desde, hasta, 3700) ? Revisar(await _repository.Depositos(desde!.Value, hasta!.Value, cbaId > 0 ? cbaId : null)) : Vacia();

        public async Task<Answer> Efectivo(DateTime? hoy) => Revisar(await _repository.Efectivo(Hoy(hoy)));

        public async Task<Answer> Conciliacion(DateTime? desde, DateTime? hasta, string? agrupar)
        {
            string a = agrupar == "mes" ? "mes" : "dia";
            return Rango(desde, hasta, a == "dia" ? 400 : 3700) ? Revisar(await _repository.Conciliacion(desde!.Value, hasta!.Value, a)) : Vacia();
        }

        public async Task<Answer> Meses(int anio) => AnioValido(anio) ? Revisar(await _repository.Meses(anio)) : Vacia();

        public async Task<Answer> Presupuesto(int anio, int? trimestre = null) =>
            AnioValido(anio) && (trimestre == null || trimestre is >= 1 and <= 4) ? Revisar(await _repository.Presupuesto(anio, trimestre)) : Vacia();

        public async Task<Answer> SaldoInicial() => Revisar(await _repository.SaldoInicial());

        public async Task<Answer> GuardarSaldoInicial(SaldoInicialGuardarDTO obj)
        {
            if (obj == null || !FechaValida(obj.Fecha)) return Rechazo("Indique la fecha del saldo inicial.");
            if (obj.Monto <= 0) return Rechazo("El monto debe ser mayor que cero.");
            if (string.IsNullOrWhiteSpace(obj.Motivo)) return Rechazo("Escriba el motivo (por ejemplo: efectivo en caja al empezar a usar el sistema).");
            if (Largo(obj.Motivo, 300)) return Rechazo("El motivo admite hasta 300 caracteres.");
            return Escritura(await _repository.GuardarSaldoInicial(obj), "No se pudo registrar el saldo inicial.");
        }

        public async Task<Answer> AnularSaldoInicial(EgresoAnularDTO obj)
        {
            if (obj == null || string.IsNullOrWhiteSpace(obj.Motivo)) return Rechazo("Escriba por qué se anula el saldo inicial.");
            if (Largo(obj.Motivo, 300)) return Rechazo("El motivo admite hasta 300 caracteres.");
            return Escritura(await _repository.AnularSaldoInicial(obj), "No se pudo anular el saldo inicial.");
        }

        public async Task<Answer> IngresosEgresos(int anio) => AnioValido(anio) ? Revisar(await _repository.IngresosEgresos(anio)) : Vacia();

        // ── Escrituras ──
        public async Task<Answer> GuardarCategoria(CategoriaGastoGuardarDTO obj)
        {
            if (obj == null || string.IsNullOrWhiteSpace(obj.Cga_Nombre)) return Rechazo("Escriba el nombre de la categoría.");
            if (Largo(obj.Cga_Nombre, 80)) return Rechazo("El nombre admite hasta 80 caracteres.");
            if (Largo(obj.Cga_Codigo, 10)) return Rechazo("El código admite hasta 10 caracteres.");
            if (Largo(obj.Cga_Descripcion, 200)) return Rechazo("La descripción admite hasta 200 caracteres.");
            return Escritura(await _repository.GuardarCategoria(obj), "No se pudo guardar la categoría.");
        }

        public async Task<Answer> GuardarGasto(GastoGuardarDTO obj)
        {
            if (obj == null) return Rechazo("No llegó el gasto.");
            if (string.IsNullOrWhiteSpace(obj.Gas_Descripcion)) return Rechazo("Escriba qué se compró o pagó.");
            if (!FechaValida(obj.Gas_Fecha)) return Rechazo("Indique la fecha del gasto.");
            if (obj.Gas_Monto <= 0) return Rechazo("El monto debe ser mayor que cero.");
            if (obj.Cga_Id <= 0) return Rechazo("Elija en qué se gastó.");
            if (obj.Fpa_Id <= 0) return Rechazo("Elija con qué se pagó.");
            if (Largo(obj.Gas_Descripcion, 255) || Largo(obj.Gas_Proveedor, 150) || Largo(obj.Gas_Factura, 50)
                || Largo(obj.Gas_Referencia, 100) || Largo(obj.Gas_Nota, 2000))
                return Rechazo("Algún texto es demasiado largo.");
            return Escritura(await _repository.GuardarGasto(obj), "No se pudo guardar el gasto.");
        }

        public async Task<Answer> AnularGasto(EgresoAnularDTO obj)
        {
            if (obj == null || obj.Id <= 0) return Rechazo("No llegó el gasto.");
            if (string.IsNullOrWhiteSpace(obj.Motivo)) return Rechazo("Escriba por qué se anula el gasto.");
            if (Largo(obj.Motivo, 300)) return Rechazo("El motivo admite hasta 300 caracteres.");
            return Escritura(await _repository.AnularGasto(obj), "No se pudo anular el gasto.");
        }

        public async Task<Answer> GuardarCuentaBanco(CuentaBancoGuardarDTO obj)
        {
            if (obj == null || string.IsNullOrWhiteSpace(obj.Cba_Banco)) return Rechazo("Escriba el nombre del banco.");
            if (string.IsNullOrWhiteSpace(obj.Cba_Numero)) return Rechazo("Escriba el número de cuenta.");
            if (Largo(obj.Cba_Banco, 80) || Largo(obj.Cba_Numero, 40) || Largo(obj.Cba_Nombre, 80)) return Rechazo("Algún texto es demasiado largo.");
            return Escritura(await _repository.GuardarCuentaBanco(obj), "No se pudo guardar la cuenta.");
        }

        public async Task<Answer> GuardarDeposito(DepositoGuardarDTO obj)
        {
            if (obj == null || obj.Cba_Id <= 0) return Rechazo("Elija la cuenta del banco donde se depositó.");
            if (!FechaValida(obj.Dep_Fecha)) return Rechazo("Indique la fecha del depósito.");
            if (obj.Dep_Monto <= 0) return Rechazo("El monto debe ser mayor que cero.");
            if (string.IsNullOrWhiteSpace(obj.Dep_Referencia)) return Rechazo("Escriba el número de la boleta de depósito.");
            if (Largo(obj.Dep_Referencia, 100) || Largo(obj.Dep_Nota, 2000)) return Rechazo("Algún texto es demasiado largo.");
            return Escritura(await _repository.GuardarDeposito(obj), "No se pudo registrar el depósito.");
        }

        public async Task<Answer> AnularDeposito(EgresoAnularDTO obj)
        {
            if (obj == null || obj.Id <= 0) return Rechazo("No llegó el depósito.");
            if (string.IsNullOrWhiteSpace(obj.Motivo)) return Rechazo("Escriba por qué se anula el depósito.");
            if (Largo(obj.Motivo, 300)) return Rechazo("El motivo admite hasta 300 caracteres.");
            return Escritura(await _repository.AnularDeposito(obj), "No se pudo anular el depósito.");
        }

        public async Task<Answer> GuardarPresupuesto(PresupuestoGuardarDTO obj)
        {
            if (obj == null || !AnioValido(obj.Anio)) return Rechazo("Elija un año válido.");
            if (obj.Tipo != "G" && obj.Tipo != "I") return Rechazo("Diga si el monto es de un gasto o de un ingreso.");
            if (obj.RefId <= 0) return Rechazo("Elija la categoría de gasto o el concepto de pago.");
            if (obj.Monto < 0) return Rechazo("El monto no puede ser negativo.");
            if (obj.Trimestre != null && (obj.Trimestre < 1 || obj.Trimestre > 4)) return Rechazo("El trimestre debe ser de 1 a 4.");
            if (Largo(obj.Nota, 1000)) return Rechazo("La nota admite hasta 1000 caracteres.");
            return Escritura(await _repository.GuardarPresupuesto(obj), "No se pudo guardar el presupuesto.");
        }

        public async Task<Answer> QuitarPresupuesto(PresupuestoQuitarDTO obj) =>
            obj == null || obj.Pre_Id <= 0 ? Rechazo("No llegó el monto del presupuesto.")
                : Escritura(await _repository.QuitarPresupuesto(obj), "No se pudo quitar el monto del presupuesto.");

        public async Task<Answer> CambiarMes(MesContableCambiarDTO obj)
        {
            if (obj == null || !AnioValido(obj.Anio) || obj.Mes < 1 || obj.Mes > 12) return Rechazo("Elija un mes válido.");
            if (!obj.Cerrar && string.IsNullOrWhiteSpace(obj.Motivo)) return Rechazo("Escriba por qué se reabre el mes.");
            if (Largo(obj.Motivo, 300)) return Rechazo("El motivo admite hasta 300 caracteres.");
            return Escritura(await _repository.CambiarMes(obj), "No se pudo cambiar el mes.");
        }
    }
}
