using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Repositories;
using Gestion.Colegial.Entities;
using Microsoft.AspNetCore.Mvc;
using System.Threading.Tasks;
using Gestion.Colegial.Api.Seguridad;

namespace Gestion.Colegial.Api.Controllers
{
    [ApiController]
    [Route("api/v1/[controller]")]
    public class BitacoraController : ControllerBase
    {
        private readonly IBitacoraService _service;
        private readonly ICuentasRepository _cuentas;
        public BitacoraController(IBitacoraService service, ICuentasRepository cuentas) { _service = service; _cuentas = cuentas; }

        [HttpGet("ListAsync")]
        public async Task<IActionResult> List(int? Usu_Id, string Bit_Tabla, int? Top)
        {
            Answer answer = await _service.List(Usu_Id, Bit_Tabla, Top);
            return Ok(answer.Data);
        }

        /// <summary>Bitácora con filtros: rango de fechas, usuario y acción (script 111).</summary>
        [HttpGet("BuscarAsync")]
        [RequierePantalla("Bitácora de actividad")]
        public async Task<IActionResult> Buscar(DateTime? desde, DateTime? hasta, int? usuId, string? accion, int? top)
        {
            return Ok((await _cuentas.BitacoraBuscar(desde, hasta, usuId, string.IsNullOrWhiteSpace(accion) ? null : accion.Trim(), Math.Clamp(top ?? 1000, 1, 5000))).Lista());
        }

        [HttpGet("AccionesAsync")]
        [RequierePantalla("Bitácora de actividad")]
        public async Task<IActionResult> Acciones() => Ok((await _cuentas.BitacoraAcciones()).Lista());

        [HttpPost("CreateAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "Usu_Id")]
        public async Task<IActionResult> Create([FromBody] BitacoraRequest request)
        {
            Answer answer = await _service.Insert(request.Usu_Id, request.Bit_Accion, request.Bit_Tabla, request.Bit_RegistroId, request.Bit_Descripcion, request.Bit_Ip);
            return Ok(answer);
        }

        [HttpGet("ByAlumnoAsync")]
        public async Task<IActionResult> ByAlumno(int Alu_Id)
        {
            Answer answer = await _service.ByAlumno(Alu_Id);
            return Ok(answer.Data);
        }
    }

    public class BitacoraRequest
    {
        public int Usu_Id { get; set; }
        public string Bit_Accion { get; set; }
        public string Bit_Tabla { get; set; }
        public int? Bit_RegistroId { get; set; }
        public string Bit_Descripcion { get; set; }
        public string Bit_Ip { get; set; }
    }
}
