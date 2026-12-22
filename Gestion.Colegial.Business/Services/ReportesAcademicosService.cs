using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>Reportes académicos para Dirección (solo lectura).</summary>
    public class ReportesAcademicosService : IReportesAcademicosService
    {
        private readonly IReportesAcademicosRepository _repository;

        public ReportesAcademicosService(IReportesAcademicosRepository repository)
        {
            _repository = repository;
        }

        /// <summary>Marca el error para el log sin perder Data (las lecturas devuelven "" al fallar).</summary>
        private static Answer Revisar(Answer answer)
        {
            if (answer.Access)
            {
                answer.Message = MessageShow.Error;
                Logs.Error(answer);
            }
            return answer;
        }

        public async Task<Answer> DocentesPaseLista(DateTime desde, DateTime hasta, int? nivId, int? cunId, int? seaId, int? empId, string? estado)
        {
            if (desde.Date > hasta.Date) (desde, hasta) = (hasta, desde);
            return Revisar(await _repository.DocentesPaseLista(desde.Date, hasta.Date, nivId, cunId, seaId, empId, estado));
        }

        public async Task<Answer> DocentesResumen(DateTime desde, DateTime hasta, int? nivId, int? cunId, int? seaId, int? empId)
        {
            if (desde.Date > hasta.Date) (desde, hasta) = (hasta, desde);
            return Revisar(await _repository.DocentesResumen(desde.Date, hasta.Date, nivId, cunId, seaId, empId));
        }

        public async Task<Answer> Docentes(int anio) => Revisar(await _repository.Docentes(anio));
        public async Task<Answer> Secciones(int aniId) => Revisar(await _repository.Secciones(aniId));
        public async Task<Answer> AlumnosSeccion(int seaId) => Revisar(await _repository.AlumnosSeccion(seaId));
        public async Task<Answer> NotasRaras(int anio, int semId, int pacId) => Revisar(await _repository.NotasRaras(anio, semId, pacId));
        public async Task<Answer> Ranking(int anio, int? semId, int? pacId, int? nivId, int? cunId, int? seaId) =>
            Revisar(await _repository.Ranking(anio, semId, pacId, nivId, cunId, seaId));
        public async Task<Answer> Desglose(int anio, int? semId, int? pacId, int? nivId, int? cunId, int? seaId) =>
            Revisar(await _repository.Desglose(anio, semId, pacId, nivId, cunId, seaId));
        public async Task<Answer> Progreso(int anio, int semId, int pacId, int seaId, int? aluId) =>
            Revisar(await _repository.Progreso(anio, semId, pacId, seaId, aluId));
    }
}
