using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Comentarios del docente en el boletín (script 102, espejo de RosarioSIS "Report Card Comments"):
    /// banco de comentarios codificados por categoría, comentario por alumno × materia × parcial y
    /// comentario general del docente guía. El usuario (usuId / Usuario) lo pone el servidor con el
    /// usuario firmado; el procedimiento vuelve a validar el alcance (el docente solo en sus horarios,
    /// el general solo el guía de la sección) y el parcial cerrado.
    /// Las escrituras responden { Ok, Id, Estado, Mensaje }.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "usuId", "Usuario")]
    public class ComentariosBoletinController : ControllerBase
    {
        private const string Captura = "Cuaderno de notas";
        private const string EditarBanco = "Editar banco de comentarios";
        private const string VerBoletin = "Boletín de calificaciones|Constancias y expediente";

        private readonly IComentariosBoletinService _service;
        public ComentariosBoletinController(IComentariosBoletinService service) { _service = service; }

        private static object Lista(Answer answer) => answer.Access || answer.Data is string || answer.Data == null ? Array.Empty<object>() : answer.Data;

        private IActionResult Escritura(Answer answer, string general)
        {
            if (answer.Access || answer.Data is not ComentarioEscrituraResult r)
                return Ok(new { Ok = false, Id = 0, Estado = (string?)null, Mensaje = answer.Message ?? general });
            return Ok(new { Ok = true, r.Id, r.Estado, Mensaje = (string?)null });
        }

        /// <summary>Lista de captura: con error de alcance responde { Error, Message } para mostrarlo.</summary>
        private IActionResult ListaCaptura(Answer answer)
        {
            if (answer.Access) return Ok(new { Error = true, Message = answer.Message });
            return Ok(Lista(answer));
        }

        // ── Banco ──
        [HttpGet("BancoAsync")]
        [RequierePantalla(Captura + "|" + EditarBanco)]
        public async Task<IActionResult> Banco(bool soloActivos) => Ok(Lista(await _service.Banco(soloActivos)));

        [HttpGet("CategoriasAsync")]
        [RequierePantalla(Captura + "|" + EditarBanco)]
        public async Task<IActionResult> Categorias() => Ok(Lista(await _service.Categorias()));

        [HttpGet("ConfigAsync")]
        [RequierePantalla(Captura + "|" + EditarBanco)]
        public async Task<IActionResult> Config()
        {
            Answer a = await _service.Config();
            return Ok(a.Access || a.Data is not ComentarioConfigResult c ? new ComentarioConfigResult { MaxCodigos = 3, MaxTexto = 250 } : c);
        }

        [HttpPost("CategoriaGuardarAsync")]
        [RequierePantalla(EditarBanco)]
        public async Task<IActionResult> CategoriaGuardar([FromBody] ComentarioCategoriaRequest r) =>
            Escritura(await _service.CategoriaGuardar(r.Cca_Id, r.Nombre, r.Orden, r.Usuario), "No se pudo guardar la categoría.");

        [HttpPost("CategoriaEliminarAsync")]
        [RequierePantalla(EditarBanco)]
        public async Task<IActionResult> CategoriaEliminar([FromBody] ComentarioIdRequest r) =>
            Escritura(await _service.CategoriaEliminar(r.Id, r.Usuario), "No se pudo borrar la categoría.");

        [HttpPost("BancoGuardarAsync")]
        [RequierePantalla(EditarBanco)]
        public async Task<IActionResult> BancoGuardar([FromBody] ComentarioBancoRequest r) =>
            Escritura(await _service.BancoGuardar(r.Cbo_Id, r.Cca_Id, r.Codigo, r.Texto, r.EsActivo, r.Usuario), "No se pudo guardar el comentario del banco.");

        [HttpPost("BancoEliminarAsync")]
        [RequierePantalla(EditarBanco)]
        public async Task<IActionResult> BancoEliminar([FromBody] ComentarioIdRequest r) =>
            Escritura(await _service.BancoEliminar(r.Id, r.Usuario), "No se pudo borrar el comentario del banco.");

        [HttpPost("ConfigGuardarAsync")]
        [RequierePantalla(EditarBanco)]
        public async Task<IActionResult> ConfigGuardar([FromBody] ComentarioConfigRequest r) =>
            Escritura(await _service.ConfigGuardar(r.MaxCodigos, r.Usuario), "No se pudo guardar la configuración.");

        // ── Captura ──
        [HttpGet("MateriaAsync")]
        [RequierePantalla(Captura)]
        public async Task<IActionResult> Materia(int horId, int pacId, int usuId) => ListaCaptura(await _service.Materia(horId, pacId, usuId));

        [HttpGet("SeccionesAsync")]
        [RequierePantalla(Captura)]
        public async Task<IActionResult> Secciones(int usuId) => Ok(Lista(await _service.Secciones(usuId)));

        [HttpGet("GeneralAsync")]
        [RequierePantalla(Captura)]
        public async Task<IActionResult> General(int seaId, int semId, int pacId, int usuId) => ListaCaptura(await _service.General(seaId, semId, pacId, usuId));

        [HttpPost("GuardarAsync")]
        [RequierePantalla(Captura)]
        public async Task<IActionResult> Guardar([FromBody] ComentarioGuardarRequest r) =>
            Escritura(await _service.Guardar(r.Alu_Id, r.Hor_Id, r.Sea_Id, r.Sem_Id, r.Pac_Id, r.Codigos, r.Texto, r.Usuario), "No se pudo guardar el comentario.");

        // ── Consulta ──
        /// <summary>Comentarios del alumno en el año: boletín en pantalla y ficha del alumno.</summary>
        [HttpGet("AlumnoAsync")]
        [RequierePantalla(VerBoletin)]
        public async Task<IActionResult> Alumno(int aluId, int anio) => Ok(Lista(await _service.Alumno(aluId, anio)));

        /// <summary>Portal de padres: solo el encargado del alumno y solo parciales publicados.</summary>
        [HttpGet("PortalAsync")]
        [RequierePantalla("Portal de padres")]
        public async Task<IActionResult> Portal(int usuId, int aluId, int? anio) => Ok(Lista(await _service.Portal(usuId, aluId, anio)));
    }

    public class ComentarioIdRequest
    {
        public int Id { get; set; }
        public int Usuario { get; set; }
    }

    public class ComentarioCategoriaRequest
    {
        public int? Cca_Id { get; set; }
        public string? Nombre { get; set; }
        public int Orden { get; set; }
        public int Usuario { get; set; }
    }

    public class ComentarioBancoRequest
    {
        public int? Cbo_Id { get; set; }
        public int Cca_Id { get; set; }
        public string? Codigo { get; set; }
        public string? Texto { get; set; }
        public bool EsActivo { get; set; } = true;
        public int Usuario { get; set; }
    }

    public class ComentarioConfigRequest
    {
        public int MaxCodigos { get; set; }
        public int Usuario { get; set; }
    }

    public class ComentarioGuardarRequest
    {
        public int Alu_Id { get; set; }
        public int? Hor_Id { get; set; }
        public int? Sea_Id { get; set; }
        public int? Sem_Id { get; set; }
        public int Pac_Id { get; set; }
        /// <summary>Cbo_Id del banco separados por coma, en el orden elegido.</summary>
        public string? Codigos { get; set; }
        public string? Texto { get; set; }
        public int Usuario { get; set; }
    }
}
