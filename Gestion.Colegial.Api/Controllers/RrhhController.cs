using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.DataAccess.Repositories;
using Microsoft.AspNetCore.Mvc;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// RRHH: datos laborales del empleado (el salario y la cuenta bancaria solo con la pantalla
    /// "Ver datos salariales de empleados"), calendario de ausencias, resumen de asistencia, datos de
    /// una solicitud de vacaciones (para el aviso por correo) e importador de empleados y encargados.
    /// </summary>
    [ApiController]
    [Route("api/v1/[controller]")]
    public class RrhhController : ControllerBase
    {
        private const string PantallaSalario = "Ver datos salariales de empleados";
        private readonly RrhhRepository _repo;
        public RrhhController(RrhhRepository repo) { _repo = repo; }

        private static object? Primera(List<List<Dictionary<string, object?>>> r) => r.Count > 0 ? r[0].FirstOrDefault() : null;
        private static object Lista(List<List<Dictionary<string, object?>>> r) => r.Count > 0 ? r[0] : new List<Dictionary<string, object?>>();

        /// <summary>Datos laborales. Sin la pantalla salarial, salario y cuenta bancaria salen vacíos.</summary>
        [HttpGet("LaboralAsync")]
        [PermisoDelServidor(PantallaSalario, "verSalario")]
        public async Task<IActionResult> Laboral(int empId, bool verSalario = false)
            => Ok(Primera(await _repo.Ejecutar("app.PR_Empleados_Laboral_Find", ("@Emp_Id", empId), ("@VerSalario", verSalario))));

        [HttpPost("LaboralGuardarAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        [PermisoDelServidor(PantallaSalario, "EditaSalario")]
        [RequierePantalla("Crear empleados|Editar empleados")]
        public async Task<IActionResult> LaboralGuardar([FromBody] LaboralRequest r)
            => Ok(Primera(await _repo.Ejecutar("app.PR_Empleados_Laboral_Save",
                ("@Emp_Id", r.EmpId), ("@Emp_Codigo", r.EmpCodigo), ("@FechaIngreso", r.FechaIngreso), ("@TipoContrato", r.TipoContrato),
                ("@SalarioBase", r.SalarioBase), ("@ContactoNombre", r.ContactoNombre), ("@ContactoParentesco", r.ContactoParentesco),
                ("@ContactoTelefono", r.ContactoTelefono), ("@Banco", r.Banco), ("@TipoCuenta", r.TipoCuenta), ("@NumeroCuenta", r.NumeroCuenta),
                ("@EditaSalario", r.EditaSalario), ("@Usuario", r.Usuario))));

        /// <summary>Ficha 360 del empleado: { Datos, Clases, Vacaciones } (los tres resultados del procedimiento).</summary>
        [HttpGet("Ficha360Async")]
        public async Task<IActionResult> Ficha360(int empId)
        {
            var r = await _repo.Ejecutar("app.PR_Empleados_Ficha360", ("@Emp_Id", empId));
            return Ok(new
            {
                Datos = r.Count > 0 ? r[0].FirstOrDefault() : null,
                Clases = r.Count > 1 ? r[1] : new List<Dictionary<string, object?>>(),
                Vacaciones = r.Count > 2 ? r[2] : new List<Dictionary<string, object?>>()
            });
        }

        [HttpGet("AusenciasAsync")]
        public async Task<IActionResult> Ausencias(int anio, int mes, int? carId)
            => Ok(Lista(await _repo.Ejecutar("app.PR_Rrhh_Ausencias", ("@Anio", anio), ("@Mes", mes), ("@Car_Id", carId))));

        [HttpGet("AsistenciaResumenAsync")]
        public async Task<IActionResult> AsistenciaResumen(int anio, int? carId)
            => Ok(Lista(await _repo.Ejecutar("app.PR_Rrhh_AsistenciaResumen", ("@Anio", anio), ("@Car_Id", carId))));

        [HttpGet("VacacionDatosAsync")]
        public async Task<IActionResult> VacacionDatos(int vacId)
            => Ok(Primera(await _repo.Ejecutar("app.PR_Rrhh_VacacionDatos", ("@Vac_Id", vacId))));

        /// <summary>Respuesta: { Errores: [{Fila,Campo,Mensaje}], Resumen: {Total,ConError,Validas,Importadas,Nuevas,Vinculos,SoloValidar} }.</summary>
        [HttpPost("ImportarEmpleadosAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        [PermisoDelServidor(PantallaSalario, "EditaSalario")]
        [RequierePantalla("Crear empleados")]
        public async Task<IActionResult> ImportarEmpleados([FromBody] ImportarRequest r)
        {
            var res = await _repo.Ejecutar("app.PR_Importar_Empleados", ("@Json", r.Filas), ("@SoloValidar", r.SoloValidar), ("@Usuario", r.Usuario), ("@EditaSalario", r.EditaSalario));
            return Ok(new { Errores = res[0], Resumen = res[1].FirstOrDefault() });
        }

        [HttpPost("ImportarEncargadosAsync")]
        [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
        [RequierePantalla("Crear encargados")]
        public async Task<IActionResult> ImportarEncargados([FromBody] ImportarRequest r)
        {
            var res = await _repo.Ejecutar("app.PR_Importar_Encargados", ("@Json", r.Filas), ("@SoloValidar", r.SoloValidar), ("@Usuario", r.Usuario));
            return Ok(new { Errores = res[0], Resumen = res[1].FirstOrDefault() });
        }
    }

    public class LaboralRequest
    {
        public int EmpId { get; set; }
        public string? EmpCodigo { get; set; }
        public DateTime? FechaIngreso { get; set; }
        public string? TipoContrato { get; set; }
        public decimal? SalarioBase { get; set; }
        public string? ContactoNombre { get; set; }
        public string? ContactoParentesco { get; set; }
        public string? ContactoTelefono { get; set; }
        public string? Banco { get; set; }
        public string? TipoCuenta { get; set; }
        public string? NumeroCuenta { get; set; }
        public bool EditaSalario { get; set; }
        public int Usuario { get; set; }
    }

    public class ImportarRequest
    {
        /// <summary>Arreglo JSON con las filas ya leídas del archivo.</summary>
        public string Filas { get; set; } = "[]";
        public bool SoloValidar { get; set; } = true;
        public bool EditaSalario { get; set; }
        public int Usuario { get; set; }
    }
}
