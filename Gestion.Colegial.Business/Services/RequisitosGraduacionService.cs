using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Requisitos de graduación por carrera (espejo de Skuul: GraduationPlan, GraduationRequirement,
    /// GraduationExemption y GraduationProgress). Las reglas las aplica el procedimiento (script 096);
    /// aquí se repiten las de forma para responder antes.
    /// </summary>
    public class RequisitosGraduacionService : IRequisitosGraduacionService
    {
        private static readonly string[] Operadores = { "todos", "alguno", "al_menos", "al_menos_creditos" };
        private static readonly string[] Tipos = { "materia", "horas", "documento", "manual" };
        private static readonly string[] Listas = { "carreras", "grados", "secciones", "materias", "documentos", "conceptos" };

        private readonly IRequisitosGraduacionRepository _repository;

        public RequisitosGraduacionService(IRequisitosGraduacionRepository repository)
        {
            _repository = repository;
        }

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

        /// <summary>Un error de validación del procedimiento (THROW 50096) llega tal cual; otro se registra y se generaliza.</summary>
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

        private static string? SinUsuario(GraduacionAccionDTO? obj) =>
            obj == null ? "No llegaron datos." : (obj.Usuario == null || obj.Usuario <= 0 ? "No tiene permiso para esta acción." : null);

        public async Task<Answer> Planes() => Revisar(await _repository.Planes());
        public async Task<Answer> PlanNodos(int pgrId) => Revisar(await _repository.PlanNodos(pgrId));
        public async Task<Answer> PlanRequisitos(int pgrId) => Revisar(await _repository.PlanRequisitos(pgrId));
        public async Task<Answer> Conceptos() => Revisar(await _repository.Conceptos());

        public async Task<Answer> Opciones(string tipo, int? curId, int? cunId) =>
            Listas.Contains(tipo ?? "") ? Revisar(await _repository.Opciones(tipo!, curId, cunId)) : Rechazo("Lista desconocida.");

        public async Task<Answer> Avance(int? curId, int? cunId, int? secId, bool soloCandidatos, int? aluId) =>
            Revisar(await _repository.Avance(curId, cunId, secId, soloCandidatos, aluId));

        public async Task<Answer> AvanceAlumno(int aluId) => Revisar(await _repository.AvanceAlumno(aluId));
        public async Task<Answer> Horas(int aluId) => Revisar(await _repository.Horas(aluId));
        public async Task<Answer> Historial(int? pgrId, int? aluId) => Revisar(await _repository.Historial(pgrId, aluId));
        public async Task<Answer> Portal(int usuId, int aluId) => Revisar(await _repository.Portal(usuId, aluId));

        public async Task<Answer> GuardarPlan(GraduacionAccionDTO obj)
        {
            string? problema = SinUsuario(obj);
            if (problema == null && string.IsNullOrWhiteSpace(obj.Nombre)) problema = "Escriba el nombre.";
            if (problema == null && (obj.Nombre ?? "").Trim().Length > 100) problema = "El nombre admite hasta 100 caracteres.";
            if (problema == null && (obj.Descripcion ?? "").Trim().Length > 1000) problema = "La descripción admite hasta 1000 caracteres.";
            if (problema == null && !Operadores.Contains(obj.Operador ?? "todos")) problema = "Elija cómo se cuentan los requisitos.";
            if (problema != null) return Rechazo(problema);
            return Escritura(await _repository.GuardarPlan(obj), "No se pudo guardar el plan.");
        }

        public async Task<Answer> EstadoPlan(GraduacionAccionDTO obj) =>
            SinUsuario(obj) is string p ? Rechazo(p) : Escritura(await _repository.EstadoPlan(obj), "No se pudo cambiar el estado.");

        public async Task<Answer> CopiarPlan(GraduacionAccionDTO obj)
        {
            if (SinUsuario(obj) is string p) return Rechazo(p);
            if (string.IsNullOrWhiteSpace(obj.Nombre)) return Rechazo("Escriba el nombre de la copia.");
            return Escritura(await _repository.CopiarPlan(obj), "No se pudo copiar el plan.");
        }

        public async Task<Answer> EliminarPlan(GraduacionAccionDTO obj) =>
            SinUsuario(obj) is string p ? Rechazo(p) : Escritura(await _repository.EliminarPlan(obj), "No se pudo quitar.");

        public async Task<Answer> GuardarRequisito(GraduacionAccionDTO obj)
        {
            if (SinUsuario(obj) is string p) return Rechazo(p);
            if (obj.Id <= 0 && !Tipos.Contains(obj.Tipo ?? "")) return Rechazo("Elija el tipo de requisito.");
            if ((obj.Descripcion ?? "").Trim().Length > 255) return Rechazo("La descripción admite hasta 255 caracteres.");
            return Escritura(await _repository.GuardarRequisito(obj), "No se pudo guardar el requisito.");
        }

        public async Task<Answer> QuitarRequisito(GraduacionAccionDTO obj) =>
            SinUsuario(obj) is string p ? Rechazo(p) : Escritura(await _repository.QuitarRequisito(obj), "No se pudo quitar el requisito.");

        public async Task<Answer> GuardarConcepto(GraduacionAccionDTO obj)
        {
            if (SinUsuario(obj) is string p) return Rechazo(p);
            if (string.IsNullOrWhiteSpace(obj.Nombre) || obj.Nombre.Trim().Length > 100) return Rechazo("Escriba el nombre (hasta 100 caracteres).");
            return Escritura(await _repository.GuardarConcepto(obj), "No se pudo guardar el tipo de horas.");
        }

        public async Task<Answer> RegistrarHoras(GraduacionAccionDTO obj)
        {
            if (SinUsuario(obj) is string p) return Rechazo(p);
            if ((obj.Texto ?? "").Trim().Length > 300) return Rechazo("La actividad admite hasta 300 caracteres.");
            return Escritura(await _repository.RegistrarHoras(obj), "No se pudieron registrar las horas.");
        }

        public async Task<Answer> QuitarHoras(GraduacionAccionDTO obj) =>
            SinUsuario(obj) is string p ? Rechazo(p) : Escritura(await _repository.QuitarHoras(obj), "No se pudo quitar el registro.");

        public async Task<Answer> MarcarCumplido(GraduacionAccionDTO obj)
        {
            if (SinUsuario(obj) is string p) return Rechazo(p);
            if ((obj.Texto ?? "").Trim().Length > 500) return Rechazo("La observación admite hasta 500 caracteres.");
            return Escritura(await _repository.MarcarCumplido(obj), "No se pudo guardar la marca.");
        }

        public async Task<Answer> Eximir(GraduacionAccionDTO obj)
        {
            if (SinUsuario(obj) is string p) return Rechazo(p);
            if ((obj.Texto ?? "").Trim().Length > 500) return Rechazo("El motivo admite hasta 500 caracteres.");
            return Escritura(await _repository.Eximir(obj), "No se pudo guardar la exención.");
        }
    }
}
