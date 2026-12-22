using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces.ModuloFinanzas;
using Gestion.Colegial.Entities.DTOs.finansas;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Contabilidad: otros ingresos (fuera de la cobranza), pagos de nómina de docentes y datos para
    /// enviar por correo el recibo y el estado de cuenta. Todas responden { Access, Message, Data }:
    /// Access = true es un error con su Message.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class ContabilidadController : ControllerBase
    {
        private readonly IContabilidadService _service;

        public ContabilidadController(IContabilidadService service)
        {
            _service = service;
        }

        // ───────────── Otros ingresos ─────────────

        [HttpGet("OtrosIngresosListarAsync")]
        [RequierePantalla("Otros ingresos")]
        public async Task<IActionResult> OtrosIngresosListar(DateTime? desde, DateTime? hasta, int? categoriaId = null, int? formaPagoId = null) =>
            Ok(await _service.OtrosIngresosListar(desde, hasta, categoriaId, formaPagoId));

        [HttpGet("OtroIngresoHistorialAsync")]
        [RequierePantalla("Otros ingresos")]
        public async Task<IActionResult> OtroIngresoHistorial(int id) => Ok(await _service.OtroIngresoHistorial(id));

        [HttpGet("CategoriasIngresoListarAsync")]
        [RequierePantalla("Otros ingresos")]
        public async Task<IActionResult> CategoriasIngresoListar(int? anio = null) => Ok(await _service.CategoriasIngresoListar(anio));

        [HttpPost("OtroIngresoGuardarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Registrar otros ingresos")]
        public async Task<IActionResult> OtroIngresoGuardar([FromBody] OtroIngresoGuardarDto entity) => Ok(await _service.OtroIngresoGuardar(entity));

        [HttpPost("OtroIngresoAnularAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Registrar otros ingresos")]
        public async Task<IActionResult> OtroIngresoAnular([FromBody] OtroIngresoAnularDto entity) => Ok(await _service.OtroIngresoAnular(entity));

        [HttpPost("CategoriaIngresoGuardarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Registrar otros ingresos")]
        public async Task<IActionResult> CategoriaIngresoGuardar([FromBody] CategoriaIngresoGuardarDto entity) => Ok(await _service.CategoriaIngresoGuardar(entity));

        // ───────────── Nómina: cerrar planilla y pagar ─────────────

        [HttpPost("NominaCerrarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Pagar nómina docentes")]
        public async Task<IActionResult> NominaCerrar([FromBody] NominaCerrarDto entity) => Ok(await _service.NominaCerrar(entity));

        [HttpGet("NominaPlanillaAsync")]
        [RequierePantalla("Nomina Docentes|Pagar nómina docentes")]
        public async Task<IActionResult> NominaPlanilla(int anio, int semestre, int mes) => Ok(await _service.NominaPlanilla(anio, semestre, mes));

        [HttpGet("NominaPlanillasAsync")]
        [RequierePantalla("Nomina Docentes|Pagar nómina docentes")]
        public async Task<IActionResult> NominaPlanillas(int anio) => Ok(await _service.NominaPlanillas(anio));

        [HttpPost("NominaPagoRegistrarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Pagar nómina docentes")]
        public async Task<IActionResult> NominaPagoRegistrar([FromBody] NominaPagoRegistrarDto entity) => Ok(await _service.NominaPagoRegistrar(entity));

        [HttpPost("NominaPagoLoteAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Pagar nómina docentes")]
        public async Task<IActionResult> NominaPagoLote([FromBody] NominaPagoLoteDto entity) => Ok(await _service.NominaPagoLote(entity));

        [HttpPost("NominaPagoAnularAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Pagar nómina docentes")]
        public async Task<IActionResult> NominaPagoAnular([FromBody] NominaPagoAnularDto entity) => Ok(await _service.NominaPagoAnular(entity));

        [HttpGet("NominaPagoHistorialAsync")]
        [RequierePantalla("Nomina Docentes|Pagar nómina docentes")]
        public async Task<IActionResult> NominaPagoHistorial(int? detalleId = null, int? empId = null, int? anio = null) =>
            Ok(await _service.NominaPagoHistorial(detalleId, empId, anio));

        [HttpGet("NominaSaldosAsync")]
        [RequierePantalla("Nomina Docentes|Pagar nómina docentes")]
        public async Task<IActionResult> NominaSaldos(int anio) => Ok(await _service.NominaSaldos(anio));

        // ───────────── Correo de cobro ─────────────

        /// <summary>Encargados con correo, resumen de deuda, cargos pendientes y últimos pagos de un alumno.</summary>
        [HttpGet("DatosCorreoCobroAsync")]
        [RequierePantalla("Crear pagos|Comprobante de pago|Estado de cuenta alumno|Listado de pagos|Listado de cuentas por cobrar")]
        public async Task<IActionResult> DatosCorreoCobro(int alumnoId = 0, int pagoId = 0) => Ok(await _service.DatosCorreoCobro(alumnoId, pagoId));
    }
}
