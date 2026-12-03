using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using System.Text.RegularExpressions;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>Carnets y etiquetas para imprimir: los datos de los alumnos, solo lectura.</summary>
    public class CarnetsService : ICarnetsService
    {
        private static readonly Regex ListaDeNumeros = new Regex(@"^\d+(,\d+)*$", RegexOptions.Compiled);
        private readonly ICarnetsRepository _repository;

        public CarnetsService(ICarnetsRepository repository)
        {
            _repository = repository;
        }

        public async Task<Answer> Alumnos(int? aniId, string? ids)
        {
            ids = string.IsNullOrWhiteSpace(ids) ? null : ids.Replace(" ", "");
            if (ids != null && !ListaDeNumeros.IsMatch(ids))
                return new Answer { Access = true, Message = "La lista de alumnos no es válida.", Data = "" };

            Answer answer = await _repository.Alumnos(aniId, ids);
            if (answer.Access)
            {
                answer.Message = MessageShow.Error;
                Logs.Error(answer);
            }
            return answer;
        }
    }
}
