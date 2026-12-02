using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Biblioteca (espejo de la biblioteca de Skuul). Las reglas del negocio (estados, cola, límites,
    /// multas) las aplica el procedimiento; aquí solo se registran los errores y se dejan pasar tal
    /// cual los mensajes de validación (THROW 50000-50099).
    /// </summary>
    public class BibliotecaService : IBibliotecaService
    {
        private readonly IBibliotecaRepository _repository;

        public BibliotecaService(IBibliotecaRepository repository)
        {
            _repository = repository;
        }

        /// <summary>Marca el error para el log sin perder Data (las lecturas devuelven "" al fallar).</summary>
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

        public async Task<Answer> Reglas() => Revisar(await _repository.Reglas());
        public async Task<Answer> Resumen() => Revisar(await _repository.Resumen());
        public async Task<Answer> Titulos() => Revisar(await _repository.Titulos());
        public async Task<Answer> Ejemplares(int? btiId) => Revisar(await _repository.Ejemplares(btiId is > 0 ? btiId : null));

        public async Task<Answer> EjemplarPorCodigo(string? codigo) =>
            string.IsNullOrWhiteSpace(codigo) ? new Answer { Access = true, Data = null }
                                              : Revisar(await _repository.EjemplarPorCodigo(codigo.Trim()));

        public async Task<Answer> Lectores(string? buscar) => Revisar(await _repository.Lectores((buscar ?? "").Trim()));
        public async Task<Answer> Prestamos(string? estado, int dias) => Revisar(await _repository.Prestamos(estado ?? "abiertos", dias));
        public async Task<Answer> Multas(string? estado) => Revisar(await _repository.Multas(estado));
        public async Task<Answer> Reservas() => Revisar(await _repository.Reservas());
        public async Task<Answer> Materias() => Revisar(await _repository.Materias());
        public async Task<Answer> Niveles() => Revisar(await _repository.Niveles());
        public async Task<Answer> Grados(int nivId) => Revisar(await _repository.Grados(nivId));
        public async Task<Answer> Secciones(int cunId) => Revisar(await _repository.Secciones(cunId));
        public async Task<Answer> SeccionPrevia(int seaId, int btiId) => Revisar(await _repository.SeccionPrevia(seaId, btiId));
        public async Task<Answer> Alumno(int aluId) => Revisar(await _repository.Alumno(aluId));
        public async Task<Answer> Portal(int usuId, int aluId) => Revisar(await _repository.Portal(usuId, aluId));
        public async Task<Answer> ReporteAtrasados() => Revisar(await _repository.ReporteAtrasados());

        public async Task<Answer> ReporteMasPrestados(DateTime? desde, DateTime? hasta)
        {
            if (desde == null || hasta == null || desde > hasta)
                return new Answer { Access = true, Message = "Elija un rango de fechas válido.", Data = "" };
            return Revisar(await _repository.ReporteMasPrestados(desde.Value, hasta.Value));
        }

        public async Task<Answer> TituloGuardar(BibliotecaTituloDTO obj) => Escritura(await _repository.TituloGuardar(obj), "No se pudo guardar el título.");
        public async Task<Answer> TituloEliminar(BibliotecaIdDTO obj) => Escritura(await _repository.TituloEliminar(obj), "No se pudo quitar el título.");
        public async Task<Answer> EjemplaresAgregar(BibliotecaEjemplaresDTO obj) => Escritura(await _repository.EjemplaresAgregar(obj), "No se pudieron agregar los ejemplares.");
        public async Task<Answer> EjemplarEditar(BibliotecaEjemplarDTO obj) => Escritura(await _repository.EjemplarEditar(obj), "No se pudo guardar el ejemplar.");
        public async Task<Answer> Prestar(BibliotecaLectorDTO obj) => Escritura(await _repository.Prestar(obj), "No se pudo registrar el préstamo.");
        public async Task<Answer> Devolver(BibliotecaDevolverDTO obj) => Escritura(await _repository.Devolver(obj), "No se pudo registrar la devolución.");
        public async Task<Answer> Renovar(BibliotecaIdDTO obj) => Escritura(await _repository.Renovar(obj), "No se pudo renovar el préstamo.");
        public async Task<Answer> PrestarSeccion(BibliotecaSeccionDTO obj) => Escritura(await _repository.PrestarSeccion(obj), "No se pudo prestar el libro a la sección.");
        public async Task<Answer> Reservar(BibliotecaLectorDTO obj) => Escritura(await _repository.Reservar(obj), "No se pudo poner en la cola.");
        public async Task<Answer> ReservaCancelar(BibliotecaIdDTO obj) => Escritura(await _repository.ReservaCancelar(obj), "No se pudo quitar de la cola.");
        public async Task<Answer> MultaCargar(BibliotecaIdDTO obj) => Escritura(await _repository.MultaCargar(obj), "No se pudo cargar la multa.");
        public async Task<Answer> MultaCondonar(BibliotecaCondonarDTO obj) => Escritura(await _repository.MultaCondonar(obj), "No se pudo condonar la multa.");
        public async Task<Answer> ReglasGuardar(BibliotecaReglasDTO obj) => Escritura(await _repository.ReglasGuardar(obj), "No se pudieron guardar las reglas.");
    }
}
