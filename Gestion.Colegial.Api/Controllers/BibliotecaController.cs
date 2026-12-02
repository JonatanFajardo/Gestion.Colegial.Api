using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Biblioteca (script 098), espejo de la biblioteca de Skuul: catálogo, mostrador de préstamos,
    /// cola de reservas, reglas de préstamo y multas.
    /// - Leer el catálogo: «Catálogo de biblioteca» (o cualquiera de las otras dos pantallas).
    /// - Títulos, ejemplares y reglas: «Administrar biblioteca».
    /// - Prestar, devolver, renovar, reservas y multas: «Mostrador de biblioteca».
    /// - Portal: «Portal de padres»; el procedimiento solo devuelve a los hijos del encargado.
    /// El usuario (usuId / Usuario) lo pone el servidor con el usuario firmado.
    /// Las escrituras responden { Ok, Id, Estado, Detalle, Monto, Fecha, Cantidad, Mensaje }.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "usuId", "Usuario")]
    public class BibliotecaController : ControllerBase
    {
        private const string Ver = "Catálogo de biblioteca|Administrar biblioteca|Mostrador de biblioteca";
        private const string Administrar = "Administrar biblioteca";
        private const string Mostrador = "Mostrador de biblioteca";
        private const string Portal_ = "Portal de padres";

        private readonly IBibliotecaService _service;

        public BibliotecaController(IBibliotecaService service)
        {
            _service = service;
        }

        private static object Lista(Answer answer) => answer.Access || answer.Data is string || answer.Data == null ? Array.Empty<object>() : answer.Data;
        private static object? Uno(Answer answer) => answer.Access || answer.Data is string ? null : answer.Data;

        private static object Resultado(Answer answer, string general)
        {
            if (answer.Access || answer.Data is not PR_Biblioteca_EscrituraResult r)
                return new { Ok = false, Id = 0, Estado = (string?)null, Detalle = (string?)null, Monto = (decimal?)null,
                             Fecha = (DateTime?)null, Cantidad = (int?)null, Mensaje = answer.Message ?? general };
            return new { Ok = true, r.Id, r.Estado, r.Detalle, r.Monto, r.Fecha, r.Cantidad, Mensaje = (string?)null };
        }

        // ───────────── Lecturas ─────────────
        [HttpGet("ReglasAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Reglas() => Ok(Uno(await _service.Reglas()));

        [HttpGet("ResumenAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Resumen() => Ok(Uno(await _service.Resumen()));

        [HttpGet("TitulosAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Titulos() => Ok(Lista(await _service.Titulos()));

        [HttpGet("EjemplaresAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Ejemplares(int? btiId) => Ok(Lista(await _service.Ejemplares(btiId)));

        [HttpGet("MateriasAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Materias() => Ok(Lista(await _service.Materias()));

        /// <summary>Préstamos y reservas de un alumno (pestaña de su ficha).</summary>
        [HttpGet("AlumnoAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> Alumno(int aluId) => Ok(Lista(await _service.Alumno(aluId)));

        [HttpGet("ReporteAtrasadosAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> ReporteAtrasados() => Ok(Lista(await _service.ReporteAtrasados()));

        [HttpGet("ReporteMasPrestadosAsync")]
        [RequierePantalla(Ver)]
        public async Task<IActionResult> ReporteMasPrestados(DateTime? desde, DateTime? hasta) =>
            Ok(Lista(await _service.ReporteMasPrestados(desde, hasta)));

        /// <summary>Un ejemplar por código; vacío si no existe.</summary>
        [HttpGet("EjemplarPorCodigoAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> EjemplarPorCodigo(string? codigo) => Ok(Uno(await _service.EjemplarPorCodigo(codigo)));

        [HttpGet("LectoresAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Lectores(string? buscar) => Ok(Lista(await _service.Lectores(buscar)));

        /// <summary>estado = abiertos · atrasados · devueltos (de los últimos «dias» días).</summary>
        [HttpGet("PrestamosAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Prestamos(string? estado, int dias = 30) => Ok(Lista(await _service.Prestamos(estado, dias)));

        [HttpGet("MultasAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Multas(string? estado) => Ok(Lista(await _service.Multas(estado)));

        [HttpGet("ReservasAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Reservas() => Ok(Lista(await _service.Reservas()));

        [HttpGet("NivelesAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Niveles() => Ok(Lista(await _service.Niveles()));

        [HttpGet("GradosAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Grados(int nivId) => Ok(Lista(await _service.Grados(nivId)));

        [HttpGet("SeccionesAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Secciones(int cunId) => Ok(Lista(await _service.Secciones(cunId)));

        [HttpGet("SeccionPreviaAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> SeccionPrevia(int seaId, int btiId) => Ok(Uno(await _service.SeccionPrevia(seaId, btiId)));

        /// <summary>Portal de padres: préstamos y reservas de un hijo del encargado de la cuenta.</summary>
        [HttpGet("PortalAsync")]
        [RequierePantalla(Portal_)]
        public async Task<IActionResult> Portal(int aluId, int? usuId) =>
            Ok(usuId is > 0 ? Lista(await _service.Portal(usuId.Value, aluId)) : Array.Empty<object>());

        // ───────────── Catálogo y reglas ─────────────
        [HttpPost("TituloGuardarAsync")]
        [RequierePantalla(Administrar)]
        public async Task<IActionResult> TituloGuardar([FromBody] BibliotecaTituloDTO obj) =>
            Ok(Resultado(await _service.TituloGuardar(obj), "No se pudo guardar el título."));

        [HttpPost("TituloEliminarAsync")]
        [RequierePantalla(Administrar)]
        public async Task<IActionResult> TituloEliminar([FromBody] BibliotecaIdDTO obj) =>
            Ok(Resultado(await _service.TituloEliminar(obj), "No se pudo quitar el título."));

        [HttpPost("EjemplaresAgregarAsync")]
        [RequierePantalla(Administrar)]
        public async Task<IActionResult> EjemplaresAgregar([FromBody] BibliotecaEjemplaresDTO obj) =>
            Ok(Resultado(await _service.EjemplaresAgregar(obj), "No se pudieron agregar los ejemplares."));

        [HttpPost("EjemplarEditarAsync")]
        [RequierePantalla(Administrar)]
        public async Task<IActionResult> EjemplarEditar([FromBody] BibliotecaEjemplarDTO obj) =>
            Ok(Resultado(await _service.EjemplarEditar(obj), "No se pudo guardar el ejemplar."));

        [HttpPost("ReglasGuardarAsync")]
        [RequierePantalla(Administrar)]
        public async Task<IActionResult> ReglasGuardar([FromBody] BibliotecaReglasDTO obj) =>
            Ok(Resultado(await _service.ReglasGuardar(obj), "No se pudieron guardar las reglas."));

        // ───────────── Mostrador ─────────────
        [HttpPost("PrestarAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Prestar([FromBody] BibliotecaLectorDTO obj) =>
            Ok(Resultado(await _service.Prestar(obj), "No se pudo registrar el préstamo."));

        [HttpPost("DevolverAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Devolver([FromBody] BibliotecaDevolverDTO obj) =>
            Ok(Resultado(await _service.Devolver(obj), "No se pudo registrar la devolución."));

        [HttpPost("RenovarAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Renovar([FromBody] BibliotecaIdDTO obj) =>
            Ok(Resultado(await _service.Renovar(obj), "No se pudo renovar el préstamo."));

        [HttpPost("PrestarSeccionAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> PrestarSeccion([FromBody] BibliotecaSeccionDTO obj) =>
            Ok(Resultado(await _service.PrestarSeccion(obj), "No se pudo prestar el libro a la sección."));

        [HttpPost("ReservarAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> Reservar([FromBody] BibliotecaLectorDTO obj) =>
            Ok(Resultado(await _service.Reservar(obj), "No se pudo poner en la cola."));

        [HttpPost("ReservaCancelarAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> ReservaCancelar([FromBody] BibliotecaIdDTO obj) =>
            Ok(Resultado(await _service.ReservaCancelar(obj), "No se pudo quitar de la cola."));

        [HttpPost("MultaCargarAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> MultaCargar([FromBody] BibliotecaIdDTO obj) =>
            Ok(Resultado(await _service.MultaCargar(obj), "No se pudo cargar la multa."));

        [HttpPost("MultaCondonarAsync")]
        [RequierePantalla(Mostrador)]
        public async Task<IActionResult> MultaCondonar([FromBody] BibliotecaCondonarDTO obj) =>
            Ok(Resultado(await _service.MultaCondonar(obj), "No se pudo condonar la multa."));
    }
}
