using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Encuestas para las familias (script 104), espejo de PortalPolls de RosarioSIS.
    /// - Crear, editar, cerrar, resultados y seguimiento: pantalla «Encuestas» (admin, director, secretaria).
    /// - Portal: «Portal de padres»; los procedimientos solo devuelven o aceptan lo que le toca al
    ///   encargado de la cuenta (por sus hijos), con el usuario firmado.
    /// El usuario (usuId / Usuario) lo pone el servidor con el usuario firmado.
    /// Las escrituras responden { Ok, Id, Estado, Mensaje }.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "usuId", "Usuario")]
    public class EncuestasController : ControllerBase
    {
        private const string Pantalla = "Encuestas";
        private const string Portal_ = "Portal de padres";

        private readonly IEncuestasService _service;

        public EncuestasController(IEncuestasService service)
        {
            _service = service;
        }

        private static object Lista(Answer answer) => answer.Access || answer.Data is string || answer.Data == null ? Array.Empty<object>() : answer.Data;
        private static object? Uno(Answer answer) => answer.Access || answer.Data is string ? null : answer.Data;

        private static object Resultado(Answer answer, string general)
        {
            if (answer.Access || answer.Data is not PR_Encuestas_EscrituraResult r)
                return new { Ok = false, Id = 0, Estado = (string?)null, Mensaje = answer.Message ?? general };
            return new { Ok = true, r.Id, r.Estado, Mensaje = (string?)null };
        }

        // ───────────── Lecturas (Secretaría / Dirección) ─────────────
        [HttpGet("ListaAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> ListaEncuestas() => Ok(Lista(await _service.Lista()));

        [HttpGet("FindAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Find(int id) => Ok(Uno(await _service.Find(id)));

        [HttpGet("PreguntasAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Preguntas(int id) => Ok(Lista(await _service.Preguntas(id)));

        [HttpGet("ResultadosAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Resultados(int id) => Ok(Lista(await _service.Resultados(id)));

        [HttpGet("SeguimientoAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Seguimiento(int id) => Ok(Lista(await _service.Seguimiento(id)));

        [HttpGet("OpcionesAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Opciones(string? tipo, int? padre) => Ok(Lista(await _service.Opciones(tipo, padre)));

        // ───────────── Escrituras (Secretaría / Dirección) ─────────────
        [HttpPost("GuardarAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Guardar([FromBody] EncuestaGuardarDTO obj) =>
            Ok(Resultado(await _service.Guardar(obj), "No se pudo guardar la encuesta."));

        [HttpPost("CerrarAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Cerrar([FromBody] EncuestaIdDTO obj) =>
            Ok(Resultado(await _service.Cerrar(obj), "No se pudo cerrar la encuesta."));

        [HttpPost("ReabrirAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Reabrir([FromBody] EncuestaIdDTO obj) =>
            Ok(Resultado(await _service.Reabrir(obj), "No se pudo volver a abrir la encuesta."));

        [HttpPost("EliminarAsync")]
        [RequierePantalla(Pantalla)]
        public async Task<IActionResult> Eliminar([FromBody] EncuestaIdDTO obj) =>
            Ok(Resultado(await _service.Eliminar(obj), "No se pudo eliminar la encuesta."));

        // ───────────── Portal de padres ─────────────
        [HttpGet("PortalListaAsync")]
        [RequierePantalla(Portal_)]
        public async Task<IActionResult> PortalLista(int? aluId, bool incluirSilenciados, int? usuId) =>
            Ok(usuId is > 0 ? Lista(await _service.PortalLista(usuId.Value, aluId, incluirSilenciados)) : Array.Empty<object>());

        [HttpGet("PortalDetalleAsync")]
        [RequierePantalla(Portal_)]
        public async Task<IActionResult> PortalDetalle(int enqId, int? aluId, int? usuId) =>
            Ok(usuId is > 0 ? Lista(await _service.PortalDetalle(usuId.Value, enqId, aluId)) : Array.Empty<object>());

        [HttpPost("PortalResponderAsync")]
        [RequierePantalla(Portal_)]
        public async Task<IActionResult> PortalResponder([FromBody] EncuestaResponderDTO obj) =>
            Ok(Resultado(await _service.PortalResponder(obj), "No se pudo guardar su respuesta."));
    }
}
