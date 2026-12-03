using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Text.Json;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Cartas a padres (script 103). Las escrituras responden un entero: id o cantidad (mayor que 0),
    /// o un código negativo (-1 duplicada/sin plantilla, -2 sin permiso de saldo o inexistente, -3 datos
    /// inválidos); 0 si falló algo inesperado.
    /// </summary>
    public class CartasPadresService : ICartasPadresService
    {
        private static readonly string[] TiposOpciones = { "niveles", "grados", "secciones", "estados" };
        private const int MaxCartas = 500;
        private readonly ICartasPadresRepository _repository;

        public CartasPadresService(ICartasPadresRepository repository)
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

        private static Answer Codigo(Answer answer)
        {
            if (answer.Access)
            {
                answer.Message = MessageShow.Error;
                Logs.Error(answer);
                answer.Data = 0;
                return answer;
            }
            answer.Data = (answer.Data as PR_tbCartas_CodigoResult)?.Codigo ?? 0;
            answer.Message = MessageShow.SuccessSave;
            return answer;
        }

        public async Task<Answer> Plantillas() => Revisar(await _repository.Plantillas());

        public async Task<Answer> GuardarPlantilla(CartaPlantillaDTO obj)
        {
            if (obj == null || string.IsNullOrWhiteSpace(obj.Cpl_Nombre) || string.IsNullOrWhiteSpace(obj.Cpl_Asunto)
                || string.IsNullOrWhiteSpace(obj.Cpl_Cuerpo) || obj.Cpl_Nombre.Trim().Length > 100
                || obj.Cpl_Asunto.Trim().Length > 200 || obj.Cpl_Cuerpo.Length > 20000)
                return new Answer { Data = -3 };
            return Codigo(await _repository.GuardarPlantilla(obj));
        }

        public async Task<Answer> EliminarPlantilla(CartaEliminarDTO obj)
        {
            if (obj == null || obj.Cpl_Id <= 0) return new Answer { Data = -3 };
            return Codigo(await _repository.EliminarPlantilla(obj));
        }

        public async Task<Answer> Opciones(string? tipo, int? padreId)
        {
            string t = (tipo ?? "").Trim().ToLowerInvariant();
            if (!TiposOpciones.Contains(t)) return new Answer { Data = Array.Empty<PR_tbCartas_OpcionResult>() };
            return Revisar(await _repository.Opciones(t, padreId));
        }

        public async Task<Answer> Destinatarios(int? nivId, int? cunId, int? secId, int? estId, bool soloConSaldo, string? buscar, string? aluIds, bool incluirSaldo)
        {
            // Solo números y comas: va directo a STRING_SPLIT.
            string? ids = null;
            if (!string.IsNullOrWhiteSpace(aluIds))
                ids = string.Join(",", aluIds.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Select(x => int.TryParse(x, out int n) && n > 0 ? n.ToString() : null).Where(x => x != null).Take(MaxCartas));
            if (ids == "") ids = "0";
            return Revisar(await _repository.Destinatarios(nivId, cunId, secId, estId, soloConSaldo, buscar, ids, incluirSaldo));
        }

        public async Task<Answer> Registrar(CartasRegistrarDTO obj)
        {
            if (obj == null || obj.Cpl_Id <= 0 || obj.Cae_Lote == Guid.Empty || obj.Cartas == null || obj.Cartas.Count == 0
                || obj.Cartas.Count > MaxCartas || obj.Usuario == null)
                return new Answer { Data = -3 };
            string json = JsonSerializer.Serialize(obj.Cartas);
            return Codigo(await _repository.Registrar(obj, json));
        }

        public async Task<Answer> Historial(int? aluId) => Revisar(await _repository.Historial(aluId));

        public async Task<Answer> Lote(Guid? lote, int? caeId, bool puedeVerSaldo) =>
            Revisar(await _repository.Lote(lote, caeId, puedeVerSaldo));
    }
}
