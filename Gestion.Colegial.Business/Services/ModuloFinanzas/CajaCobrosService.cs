using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces.ModuloFinanzas;
using Gestion.Colegial.Business.Services;
using Gestion.Colegial.DataAccess.Interfaces.Finanzas;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs.finansas;
using Gestion.Colegial.Entities.Entities;
using System.Text.Json;

namespace Gestion.Colegial.Business.Services.ModuloFinanzas
{
    /// <summary>
    /// Caja y cobros. Responde un Answer limpio { Access, Message, Data }:
    /// Access = false si salió bien (Data = el JSON del procedimiento), true si no (Message = motivo en español).
    /// </summary>
    public class CajaCobrosService : ICajaCobrosService
    {
        private readonly ICajaCobrosRepository _repository;

        public CajaCobrosService(ICajaCobrosRepository repository)
        {
            _repository = repository;
        }

        private static Answer Rechazo(string mensaje) => new Answer { Access = true, Message = mensaje, Data = null };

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

        public async Task<Answer> PrevisualizarAbono(int alumnoId, decimal monto)
        {
            if (alumnoId <= 0) return Rechazo("Elija el alumno.");
            if (monto <= 0) return Rechazo("El monto debe ser mayor que cero.");
            return Resultado(await _repository.PrevisualizarAbono(alumnoId, monto), "No se pudo calcular el reparto del abono.");
        }

        public async Task<Answer> AudienciaOpciones(int? nivelId, int? gradoId) =>
            Resultado(await _repository.AudienciaOpciones(nivelId, gradoId), "No se pudieron cargar las opciones.");

        public async Task<Answer> PagosMasivosPrevisualizar(PagoMasivoPrevisualizarDto obj)
        {
            if (obj == null) return Rechazo("No llegaron datos.");
            return Resultado(await _repository.PagosMasivosPrevisualizar(obj), "No se pudo preparar la vista previa del pago masivo.");
        }

        public async Task<Answer> PagosMasivosAplicar(PagoMasivoAplicarDto obj)
        {
            if (obj == null || obj.Alumnos.Count == 0) return Rechazo("Marque al menos un alumno.");
            if (obj.FormaPagoId <= 0) return Rechazo("Elija la forma de pago.");
            if (string.IsNullOrWhiteSpace(obj.Tipo)) return Rechazo("Elija el tipo de pago (pago de empresa, beca, convenio…).");
            return Resultado(await _repository.PagosMasivosAplicar(obj), "No se pudo aplicar el pago masivo. No se guardó nada.");
        }

        public async Task<Answer> PagosMasivosListar() =>
            Resultado(await _repository.PagosMasivosListar(), "No se pudo cargar el historial de pagos masivos.");

        public async Task<Answer> CargosMasivosPrevisualizar(CargoMasivoPrevisualizarDto obj)
        {
            if (obj == null) return Rechazo("No llegaron datos.");
            return Resultado(await _repository.CargosMasivosPrevisualizar(obj), "No se pudo preparar la vista previa de los cargos.");
        }

        public async Task<Answer> CargosMasivosGenerar(CargoMasivoGenerarDto obj)
        {
            if (obj == null || obj.Alumnos.Count == 0) return Rechazo("Marque al menos un alumno.");
            return Resultado(await _repository.CargosMasivosGenerar(obj), "No se pudieron generar los cargos. No se guardó nada.");
        }

        public async Task<Answer> EstadoCuentaLote(EstadoCuentaLoteDto obj)
        {
            if (obj == null) return Rechazo("No llegaron datos.");
            return Resultado(await _repository.EstadoCuentaLote(obj), "No se pudieron preparar los estados de cuenta.");
        }

        public async Task<Answer> PlanesListar(int? alumnoId) =>
            Resultado(await _repository.PlanesListar(alumnoId), "No se pudieron cargar los planes de pago.");

        public async Task<Answer> PlanCrear(PlanPagoCrearDto obj)
        {
            if (obj == null || obj.AlumnoId <= 0) return Rechazo("Elija el alumno.");
            if (obj.Cuotas == null || obj.Cuotas.Count == 0) return Rechazo("Agregue al menos una cuota.");
            return Resultado(await _repository.PlanCrear(obj), "No se pudo crear el plan de pago.");
        }

        public async Task<Answer> PlanCancelar(PlanPagoCancelarDto obj)
        {
            if (obj == null || obj.PlanId <= 0) return Rechazo("Elija el plan.");
            return Resultado(await _repository.PlanCancelar(obj), "No se pudo cancelar el plan.");
        }

        public async Task<Answer> PromesasListar(int? alumnoId) =>
            Resultado(await _repository.PromesasListar(alumnoId), "No se pudieron cargar las promesas de pago.");

        public async Task<Answer> PromesaCrear(PromesaPagoCrearDto obj)
        {
            if (obj == null || obj.AlumnoId <= 0) return Rechazo("Elija el alumno.");
            return Resultado(await _repository.PromesaCrear(obj), "No se pudo registrar la promesa de pago.");
        }

        public async Task<Answer> PromesaCancelar(PromesaPagoCancelarDto obj)
        {
            if (obj == null || obj.PromesaId <= 0) return Rechazo("Elija la promesa.");
            return Resultado(await _repository.PromesaCancelar(obj), "No se pudo cancelar la promesa.");
        }
    }
}
