using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces.ModuloFinanzas;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs.finansas;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Caja y cobros: abono repartido solo, pagos masivos, cargos a un grupo, estados de cuenta en lote,
    /// planes de pago y promesas. Todas responden { Access, Message, Data }: Access = true es un error con su Message.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class CajaCobrosController : ControllerBase
    {
        private readonly ICajaCobrosService _service;

        public CajaCobrosController(ICajaCobrosService service)
        {
            _service = service;
        }

        /// <summary>Cómo se repartiría un abono entre los cargos pendientes (del más viejo al más nuevo).</summary>
        [HttpGet]
        [Route("PrevisualizarAbonoAsync")]
        [RequierePantalla("Crear pagos")]
        public async Task<IActionResult> PrevisualizarAbono(int alumnoId, decimal monto) =>
            Ok(await _service.PrevisualizarAbono(alumnoId, monto));

        /// <summary>Niveles, grados (del nivel) y secciones (del grado) con alumnos activos.</summary>
        [HttpGet]
        [Route("AudienciaOpcionesAsync")]
        [RequierePantalla("Pagos masivos|Estados de cuenta en lote|Crear pagos|Crear cuentas por cobrar")]
        public async Task<IActionResult> AudienciaOpciones(int? nivelId = null, int? gradoId = null) =>
            Ok(await _service.AudienciaOpciones(nivelId, gradoId));

        [HttpPost]
        [Route("PagosMasivosPrevisualizarAsync")]
        [RequierePantalla("Pagos masivos")]
        public async Task<IActionResult> PagosMasivosPrevisualizar([FromBody] PagoMasivoPrevisualizarDto entity) =>
            Ok(await _service.PagosMasivosPrevisualizar(entity));

        [HttpPost]
        [Route("PagosMasivosAplicarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Pagos masivos")]
        public async Task<IActionResult> PagosMasivosAplicar([FromBody] PagoMasivoAplicarDto entity) =>
            Ok(await _service.PagosMasivosAplicar(entity));

        [HttpGet]
        [Route("PagosMasivosListarAsync")]
        [RequierePantalla("Pagos masivos")]
        public async Task<IActionResult> PagosMasivosListar() => Ok(await _service.PagosMasivosListar());

        [HttpPost]
        [Route("CargosMasivosPrevisualizarAsync")]
        [RequierePantalla("Crear pagos|Crear cuentas por cobrar")]
        public async Task<IActionResult> CargosMasivosPrevisualizar([FromBody] CargoMasivoPrevisualizarDto entity) =>
            Ok(await _service.CargosMasivosPrevisualizar(entity));

        [HttpPost]
        [Route("CargosMasivosGenerarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Crear pagos|Crear cuentas por cobrar")]
        public async Task<IActionResult> CargosMasivosGenerar([FromBody] CargoMasivoGenerarDto entity) =>
            Ok(await _service.CargosMasivosGenerar(entity));

        [HttpPost]
        [Route("EstadoCuentaLoteAsync")]
        [RequierePantalla("Estados de cuenta en lote")]
        public async Task<IActionResult> EstadoCuentaLote([FromBody] EstadoCuentaLoteDto entity) =>
            Ok(await _service.EstadoCuentaLote(entity));

        [HttpGet]
        [Route("PlanesListarAsync")]
        [RequierePantalla("Planes y promesas de pago|Estado de cuenta alumno|Listado de cuentas por cobrar")]
        public async Task<IActionResult> PlanesListar(int? alumnoId = null) => Ok(await _service.PlanesListar(alumnoId));

        [HttpPost]
        [Route("PlanCrearAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Editar planes y promesas")]
        public async Task<IActionResult> PlanCrear([FromBody] PlanPagoCrearDto entity) => Ok(await _service.PlanCrear(entity));

        [HttpPost]
        [Route("PlanCancelarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Editar planes y promesas")]
        public async Task<IActionResult> PlanCancelar([FromBody] PlanPagoCancelarDto entity) => Ok(await _service.PlanCancelar(entity));

        [HttpGet]
        [Route("PromesasListarAsync")]
        [RequierePantalla("Planes y promesas de pago|Estado de cuenta alumno|Listado de cuentas por cobrar")]
        public async Task<IActionResult> PromesasListar(int? alumnoId = null) => Ok(await _service.PromesasListar(alumnoId));

        [HttpPost]
        [Route("PromesaCrearAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Editar planes y promesas")]
        public async Task<IActionResult> PromesaCrear([FromBody] PromesaPagoCrearDto entity) => Ok(await _service.PromesaCrear(entity));

        [HttpPost]
        [Route("PromesaCancelarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "UsuarioId")]
        [RequierePantalla("Editar planes y promesas")]
        public async Task<IActionResult> PromesaCancelar([FromBody] PromesaPagoCancelarDto entity) => Ok(await _service.PromesaCancelar(entity));
    }
}
