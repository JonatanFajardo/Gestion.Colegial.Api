using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces.ModuloFinanzas;
using Gestion.Colegial.DataAccess.Interfaces.Finanzas;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs.finansas;
using Gestion.Colegial.Entities.Entities;
using System.Text.Json;

namespace Gestion.Colegial.Business.Services.ModuloFinanzas
{
    /// <summary>
    /// Contabilidad: otros ingresos, pagos de nómina y datos para correos de cobro.
    /// Responde un Answer limpio { Access, Message, Data }: Access = false si salió bien (Data = el JSON del
    /// procedimiento), true si no (Message = motivo en español).
    /// </summary>
    public class ContabilidadService : IContabilidadService
    {
        private readonly IContabilidadRepository _repository;

        public ContabilidadService(IContabilidadRepository repository)
        {
            _repository = repository;
        }

        private static Answer Rechazo(string mensaje) => new Answer { Access = true, Message = mensaje, Data = null };

        private static bool FechaValida(DateTime? f) => f.HasValue && f.Value.Year >= 2000 && f.Value.Year <= 2100;
        private static bool AnioValido(int a) => a >= 2000 && a <= 2100;
        private static bool Largo(string? t, int max) => (t ?? "").Trim().Length > max;

        /// <summary>Un error de validación del procedimiento (THROW 50000-50099) llega tal cual; otro se registra y se generaliza.</summary>
        private static Answer Resultado(Answer answer, string general)
        {
            if (!answer.Access && answer.Data is PR_Json_Result r && !string.IsNullOrWhiteSpace(r.Json))
            {
                using JsonDocument doc = JsonDocument.Parse(r.Json);
                return new Answer { Access = false, Message = "Listo.", Data = doc.RootElement.Clone() };
            }

            string? validacion = EventosCalendarioService.MensajeDeValidacionSql(answer);
            if (validacion == null) Logs.Error(answer);
            return Rechazo(validacion ?? general);
        }

        // ── Otros ingresos ──
        public async Task<Answer> OtrosIngresosListar(DateTime? desde, DateTime? hasta, int? categoriaId, int? formaPagoId)
        {
            if (!FechaValida(desde) || !FechaValida(hasta) || hasta!.Value < desde!.Value || (hasta.Value - desde.Value).TotalDays > 3700)
                return Rechazo("Elija un rango de fechas válido.");
            return Resultado(await _repository.OtrosIngresosListar(desde.Value, hasta.Value, categoriaId, formaPagoId), "No se pudieron cargar los ingresos.");
        }

        public async Task<Answer> OtroIngresoHistorial(int id) =>
            id <= 0 ? Rechazo("Elija el ingreso.") : Resultado(await _repository.OtroIngresoHistorial(id), "No se pudo cargar el historial.");

        public async Task<Answer> CategoriasIngresoListar(int? anio) =>
            Resultado(await _repository.CategoriasIngresoListar(anio.HasValue && AnioValido(anio.Value) ? anio : null), "No se pudieron cargar las categorías.");

        public async Task<Answer> OtroIngresoGuardar(OtroIngresoGuardarDto obj)
        {
            if (obj == null) return Rechazo("No llegó el ingreso.");
            if (string.IsNullOrWhiteSpace(obj.Descripcion)) return Rechazo("Escriba de qué es el ingreso.");
            if (obj.Monto <= 0) return Rechazo("El monto debe ser mayor que cero.");
            if (!FechaValida(obj.Fecha)) return Rechazo("Indique la fecha del ingreso.");
            if (obj.CategoriaId <= 0) return Rechazo("Elija el tipo de ingreso.");
            if (obj.FormaPagoId <= 0) return Rechazo("Elija cómo se recibió el dinero.");
            if (Largo(obj.Descripcion, 255) || Largo(obj.Pagador, 150) || Largo(obj.Referencia, 100) || Largo(obj.Nota, 2000))
                return Rechazo("Algún texto es demasiado largo.");
            return Resultado(await _repository.OtroIngresoGuardar(obj), "No se pudo guardar el ingreso.");
        }

        public async Task<Answer> OtroIngresoAnular(OtroIngresoAnularDto obj)
        {
            if (obj == null || obj.Id <= 0) return Rechazo("Elija el ingreso.");
            if (string.IsNullOrWhiteSpace(obj.Motivo)) return Rechazo("Escriba por qué se anula el ingreso.");
            return Resultado(await _repository.OtroIngresoAnular(obj), "No se pudo anular el ingreso.");
        }

        public async Task<Answer> CategoriaIngresoGuardar(CategoriaIngresoGuardarDto obj)
        {
            if (obj == null || string.IsNullOrWhiteSpace(obj.Nombre)) return Rechazo("Escriba el nombre de la categoría.");
            if (Largo(obj.Nombre, 80) || Largo(obj.Descripcion, 200)) return Rechazo("Algún texto es demasiado largo.");
            return Resultado(await _repository.CategoriaIngresoGuardar(obj), "No se pudo guardar la categoría.");
        }

        // ── Nómina ──
        public async Task<Answer> NominaCerrar(NominaCerrarDto obj)
        {
            if (obj == null || !AnioValido(obj.Anio)) return Rechazo("Elija un año válido.");
            if (obj.Semestre < 1 || obj.Semestre > 2) return Rechazo("Elija el semestre.");
            if (obj.Mes < 1 || obj.Mes > 12) return Rechazo("Elija el mes de la planilla.");
            if (obj.Lineas == null || obj.Lineas.Count == 0) return Rechazo("No hay docentes en la planilla de ese período.");
            if (obj.Lineas.Any(l => l.EmpId <= 0 || l.Neto < 0)) return Rechazo("Hay una línea de la planilla con datos no válidos.");
            if (Largo(obj.Nota, 300)) return Rechazo("La nota es demasiado larga.");
            return Resultado(await _repository.NominaCerrar(obj), "No se pudo cerrar la planilla.");
        }

        public async Task<Answer> NominaPlanilla(int anio, int semestre, int mes) =>
            !AnioValido(anio) || semestre < 1 || semestre > 2 || mes < 1 || mes > 12
                ? Rechazo("Elija año, semestre y mes válidos.")
                : Resultado(await _repository.NominaPlanilla(anio, semestre, mes), "No se pudo cargar la planilla.");

        public async Task<Answer> NominaPlanillas(int anio) =>
            !AnioValido(anio) ? Rechazo("Elija un año válido.") : Resultado(await _repository.NominaPlanillas(anio), "No se pudieron cargar las planillas.");

        public async Task<Answer> NominaPagoRegistrar(NominaPagoRegistrarDto obj)
        {
            if (obj == null || obj.DetalleId <= 0) return Rechazo("Elija al docente.");
            if (obj.Monto <= 0) return Rechazo("El monto debe ser mayor que cero.");
            if (!FechaValida(obj.Fecha)) return Rechazo("Indique la fecha del pago.");
            if (obj.FormaPagoId <= 0) return Rechazo("Elija cómo se pagó.");
            if (Largo(obj.Referencia, 100) || Largo(obj.Nota, 300)) return Rechazo("Algún texto es demasiado largo.");
            return Resultado(await _repository.NominaPagoRegistrar(obj), "No se pudo registrar el pago.");
        }

        public async Task<Answer> NominaPagoLote(NominaPagoLoteDto obj)
        {
            if (obj == null || obj.PlanillaId <= 0) return Rechazo("Elija la planilla.");
            if (!FechaValida(obj.Fecha)) return Rechazo("Indique la fecha del pago.");
            if (obj.FormaPagoId <= 0) return Rechazo("Elija cómo se pagó.");
            if (Largo(obj.Referencia, 100)) return Rechazo("La referencia es demasiado larga.");
            return Resultado(await _repository.NominaPagoLote(obj), "No se pudo registrar el pago de la planilla. No se guardó nada.");
        }

        public async Task<Answer> NominaPagoAnular(NominaPagoAnularDto obj)
        {
            if (obj == null || obj.PagoId <= 0) return Rechazo("Elija el pago.");
            if (string.IsNullOrWhiteSpace(obj.Motivo)) return Rechazo("Escriba por qué se anula el pago.");
            return Resultado(await _repository.NominaPagoAnular(obj), "No se pudo anular el pago.");
        }

        public async Task<Answer> NominaPagoHistorial(int? detalleId, int? empId, int? anio) =>
            Resultado(await _repository.NominaPagoHistorial(detalleId, empId, anio), "No se pudo cargar el historial de pagos.");

        public async Task<Answer> NominaSaldos(int anio) =>
            !AnioValido(anio) ? Rechazo("Elija un año válido.") : Resultado(await _repository.NominaSaldos(anio), "No se pudieron cargar los saldos.");

        // ── Correo de cobro ──
        public async Task<Answer> DatosCorreoCobro(int alumnoId, int pagoId) =>
            alumnoId <= 0 && pagoId <= 0 ? Rechazo("Elija el alumno o el pago.") : Resultado(await _repository.DatosCorreoCobro(alumnoId, pagoId), "No se pudieron preparar los datos del correo.");
    }
}
