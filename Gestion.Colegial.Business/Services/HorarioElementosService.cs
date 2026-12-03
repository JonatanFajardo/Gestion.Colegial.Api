using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Elementos fijos del horario (espejo de Skuul "custom timetable items"). Las reglas (días, horas,
    /// destino, año abierto, duplicados) las aplica el procedimiento; aquí se repiten las básicas para
    /// responder antes y se deja pasar el mensaje de validación del procedimiento.
    /// </summary>
    public class HorarioElementosService : IHorarioElementosService
    {
        private static readonly string[] Niveles = { "anio", "nivel", "grado", "modalidad", "seccion", "turno" };

        private readonly IHorarioElementosRepository _repository;

        public HorarioElementosService(IHorarioElementosRepository repository)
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

        public async Task<Answer> List(int aniId) => aniId > 0 ? Revisar(await _repository.List(aniId)) : Vacia();

        public async Task<Answer> Find(int helId) => helId > 0 ? Revisar(await _repository.Find(helId)) : Rechazo("No llegó el elemento.");

        public async Task<Answer> Visor(int anio) => anio is >= 2000 and <= 2100 ? Revisar(await _repository.Visor(anio)) : Vacia();

        public async Task<Answer> SeccionesVisor(int anio) => anio is >= 2000 and <= 2100 ? Revisar(await _repository.SeccionesVisor(anio)) : Vacia();

        public async Task<Answer> Opciones(string? nivel, int? aniId, int? nivId, int? cunId, int? mdaId)
        {
            string n = (nivel ?? "").Trim().ToLowerInvariant();
            if (!Niveles.Contains(n)) return Vacia();
            // Cada nivel de la cascada necesita a su padre: sin él, lista vacía.
            if (n != "anio" && n != "turno" && aniId is not > 0) return Vacia();
            if ((n == "grado" || n == "modalidad" || n == "seccion") && nivId is not > 0) return Vacia();
            if ((n == "modalidad" || n == "seccion") && cunId is not > 0) return Vacia();
            if (n == "seccion" && mdaId is not > 0) return Vacia();
            return Revisar(await _repository.Opciones(n, aniId, nivId, cunId, mdaId));
        }

        public async Task<Answer> Choque(int cunId, int secId, int? mdaId, int anio, int diaId, int horaInicio, int horaFin) =>
            cunId > 0 && secId > 0 && anio is >= 2000 and <= 2100 && diaId is >= 1 and <= 7 && horaInicio > 0 && horaFin > 0
                ? Revisar(await _repository.Choque(cunId, secId, mdaId > 0 ? mdaId : null, anio, diaId, horaInicio, horaFin))
                : Vacia();

        /// <summary>Clases del horario que quedarían encima de un elemento aún sin guardar.</summary>
        public async Task<Answer> Afectadas(HorarioElementoGuardarDTO obj) =>
            obj == null || obj.Ani_Id <= 0 || !obj.Hel_Activo ? Vacia() : Revisar(await _repository.Afectadas(obj));

        public async Task<Answer> Guardar(HorarioElementoGuardarDTO obj)
        {
            if (obj == null || obj.Ani_Id <= 0) return Rechazo("Elija el año lectivo.");
            if (string.IsNullOrWhiteSpace(obj.Hel_Nombre)) return Rechazo("Escriba el nombre (por ejemplo: Recreo).");
            if (obj.Hel_Nombre.Trim().Length > 80) return Rechazo("El nombre admite hasta 80 caracteres.");
            return Escritura(await _repository.Guardar(obj), "No se pudo guardar el elemento del horario.");
        }

        public async Task<Answer> Eliminar(HorarioElementoEliminarDTO obj) =>
            obj == null || obj.Hel_Id <= 0
                ? Rechazo("No llegó el elemento.")
                : Escritura(await _repository.Eliminar(obj), "No se pudo quitar el elemento del horario.");
    }
}
