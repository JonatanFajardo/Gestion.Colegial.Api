using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Cartas a padres: plantillas con campos, destinatarios y registro de lo emitido. El saldo
    /// pendiente solo se entrega a quien tiene «Listado de cuentas por cobrar» (incluirSaldo /
    /// puedeVerSaldo los confirma la API según el usuario firmado).
    /// Las escrituras responden un entero: id o cantidad, o un código negativo (ver el servicio).
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [RequierePantalla("Cartas a padres")]
    [PermisoDelServidor("Listado de cuentas por cobrar", "incluirSaldo", "puedeVerSaldo")]
    public class CartasPadresController : ControllerBase
    {
        private readonly ICartasPadresService _service;

        public CartasPadresController(ICartasPadresService service)
        {
            _service = service;
        }

        [HttpGet]
        [Route("PlantillasAsync")]
        public async Task<IActionResult> Plantillas() => Ok((await _service.Plantillas()).Data);

        [HttpPost]
        [Route("GuardarPlantillaAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        [RequierePantalla("Editar cartas a padres")]
        public async Task<IActionResult> GuardarPlantilla([FromBody] CartaPlantillaDTO obj) =>
            Ok((await _service.GuardarPlantilla(obj)).Data);

        [HttpPost]
        [Route("EliminarPlantillaAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        [RequierePantalla("Editar cartas a padres")]
        public async Task<IActionResult> EliminarPlantilla([FromBody] CartaEliminarDTO obj) =>
            Ok((await _service.EliminarPlantilla(obj)).Data);

        /// <summary>tipo = niveles | grados (padreId = nivel) | secciones (padreId = grado) | estados.</summary>
        [HttpGet]
        [Route("OpcionesAsync")]
        public async Task<IActionResult> Opciones(string? tipo, int? padreId = null) =>
            Ok((await _service.Opciones(tipo, padreId)).Data);

        /// <summary>Alumnos y datos para armar las cartas. aluIds = lista separada por comas.</summary>
        [HttpGet]
        [Route("DestinatariosAsync")]
        public async Task<IActionResult> Destinatarios(int? nivId = null, int? cunId = null, int? secId = null, int? estId = null,
            bool soloConSaldo = false, string? buscar = null, string? aluIds = null, bool incluirSaldo = false) =>
            Ok((await _service.Destinatarios(nivId, cunId, secId, estId, soloConSaldo, buscar, aluIds, incluirSaldo)).Data);

        [HttpPost]
        [Route("RegistrarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        public async Task<IActionResult> Registrar([FromBody] CartasRegistrarDTO obj) =>
            Ok((await _service.Registrar(obj)).Data);

        [HttpGet]
        [Route("HistorialAsync")]
        public async Task<IActionResult> Historial(int? aluId = null) => Ok((await _service.Historial(aluId)).Data);

        /// <summary>Cartas de un lote (lote) o una sola (caeId), con su texto.</summary>
        [HttpGet]
        [Route("LoteAsync")]
        public async Task<IActionResult> Lote(Guid? lote = null, int? caeId = null, bool puedeVerSaldo = false) =>
            Ok((await _service.Lote(lote, caeId, puedeVerSaldo)).Data);
    }
}
