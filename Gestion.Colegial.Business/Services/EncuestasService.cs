using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Encuestas para las familias. Las reglas (fechas, público, una respuesta por encargado, cambiar
    /// mientras esté abierta) las aplican los procedimientos; aquí solo se registran los errores y se
    /// dejan pasar los mensajes de validación (THROW 50000).
    /// </summary>
    public class EncuestasService : IEncuestasService
    {
        private readonly IEncuestasRepository _repository;

        public EncuestasService(IEncuestasRepository repository)
        {
            _repository = repository;
        }

        private static Answer Revisar(Answer answer)
        {
            if (answer.Access && answer.Data != null)
            {
                answer.Message = MessageShow.Error;
                Logs.Error(answer);
            }
            return answer;
        }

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

        public async Task<Answer> Opciones(string? tipo, int? padre) => Revisar(await _repository.Opciones(tipo ?? "", padre));
        public async Task<Answer> Lista() => Revisar(await _repository.Lista());
        public async Task<Answer> Find(int id) => Revisar(await _repository.Find(id));
        public async Task<Answer> Preguntas(int id) => Revisar(await _repository.Preguntas(id));
        public async Task<Answer> Resultados(int id) => Revisar(await _repository.Resultados(id));
        public async Task<Answer> Seguimiento(int id) => Revisar(await _repository.Seguimiento(id));
        public async Task<Answer> PortalLista(int usuId, int? aluId, bool incluirSilenciados) =>
            Revisar(await _repository.PortalLista(usuId, aluId is > 0 ? aluId : null, incluirSilenciados));
        public async Task<Answer> PortalDetalle(int usuId, int enqId, int? aluId) =>
            Revisar(await _repository.PortalDetalle(usuId, enqId, aluId is > 0 ? aluId : null));

        public async Task<Answer> Guardar(EncuestaGuardarDTO obj) =>
            Escritura(await _repository.Guardar(obj), "No se pudo guardar la encuesta.");
        public async Task<Answer> Cerrar(EncuestaIdDTO obj) =>
            Escritura(await _repository.Cerrar(obj), "No se pudo cerrar la encuesta.");
        public async Task<Answer> Reabrir(EncuestaIdDTO obj) =>
            Escritura(await _repository.Reabrir(obj), "No se pudo volver a abrir la encuesta.");
        public async Task<Answer> Eliminar(EncuestaIdDTO obj) =>
            Escritura(await _repository.Eliminar(obj), "No se pudo eliminar la encuesta.");
        public async Task<Answer> PortalResponder(EncuestaResponderDTO obj) =>
            Escritura(await _repository.PortalResponder(obj), "No se pudo guardar su respuesta.");
    }
}
