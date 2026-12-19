using Gestion.Colegial.Api.Seguridad;
using Gestion.Colegial.DataAccess.Repositories;
using Microsoft.AspNetCore.Mvc;
using System.Data.SqlClient;
using R = Gestion.Colegial.DataAccess.Repositories.EstudiantesRepository;

namespace Gestion.Colegial.Api.Controllers
{
    /// <summary>
    /// Ayudas comunes de las pantallas de Estudiantes (scripts 125 a 128).
    /// Lecturas: devuelven la lista de filas. Escrituras: { Ok, Mensaje } (en éxito, "Mensaje" trae el dato
    /// útil como texto: un Id o un aviso); en error, 400 con { Ok = false, Mensaje }.
    /// </summary>
    public abstract class EstudiantesBase : ControllerBase
    {
        protected readonly IEstudiantesRepository Repo;
        protected EstudiantesBase(IEstudiantesRepository repo) { Repo = repo; }

        protected async Task<IActionResult> Lista(string sp, params SqlParameter[] p)
        {
            var r = await Repo.Ejecutar(sp, p);
            return r.Ok ? Ok(r.Filas) : BadRequest(new { Ok = false, Mensaje = r.Error });
        }

        protected async Task<IActionResult> Escribir(string sp, string? columnaMensaje, params SqlParameter[] p)
        {
            var r = await Repo.Ejecutar(sp, p);
            if (!r.Ok) return BadRequest(new { Ok = false, Mensaje = r.Error });
            string? texto = null;
            if (columnaMensaje != null && r.Primera != null && r.Primera.TryGetValue(columnaMensaje, out var v) && v != null)
                texto = Convert.ToString(v, System.Globalization.CultureInfo.InvariantCulture);
            return Ok(new { Ok = true, Mensaje = texto });
        }
    }

    // ───────────────────────────── Foto, retiro y reingreso de alumnos (script 125) ─────────────────────────────

    public class FotoAlumnoRequest { public int Alu_Id { get; set; } public string? Imagen { get; set; } public int Usuario { get; set; } }
    public class RetiroRequest
    {
        public int Alu_Id { get; set; }
        public DateTime Fecha { get; set; }
        public string? Motivo { get; set; }
        public string? Observacion { get; set; }
        public int Usuario { get; set; }
    }
    public class ReingresoRequest { public int Alu_Id { get; set; } public DateTime Fecha { get; set; } public string? Observacion { get; set; } public int Usuario { get; set; } }

    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
    public class MovimientosAlumnoController : EstudiantesBase
    {
        public MovimientosAlumnoController(IEstudiantesRepository repo) : base(repo) { }

        /// <summary>Persona y estado del alumno (para guardar su foto).</summary>
        [HttpGet("AlumnoAsync")]
        [RequierePantalla("Editar alumnos|Retirar alumnos|Listado de alumnos")]
        public Task<IActionResult> Alumno(int aluId) => Lista("app.PR_Estudiantes_AlumnoPer", R.Entero("@Alu_Id", aluId));

        [HttpPost("FotoAsync")]
        [RequierePantalla("Editar alumnos")]
        public Task<IActionResult> Foto([FromBody] FotoAlumnoRequest m) =>
            Escribir("app.PR_Estudiantes_FotoGuardar", "Per_Id", R.Entero("@Alu_Id", m.Alu_Id), R.Ascii("@Imagen", m.Imagen), R.Entero("@Usuario", m.Usuario));

        [HttpPost("RetirarAsync")]
        [RequierePantalla("Retirar alumnos")]
        public Task<IActionResult> Retirar([FromBody] RetiroRequest m) =>
            Escribir("app.PR_Estudiantes_Retirar", null, R.Entero("@Alu_Id", m.Alu_Id), R.Fecha("@Fecha", m.Fecha),
                     R.Ascii("@Motivo", m.Motivo), R.Texto("@Observacion", m.Observacion), R.Entero("@Usuario", m.Usuario));

        /// <summary>"Mensaje" trae un aviso si el reingreso quedó sin inscripción del año.</summary>
        [HttpPost("ReingresarAsync")]
        [RequierePantalla("Retirar alumnos")]
        public Task<IActionResult> Reingresar([FromBody] ReingresoRequest m) =>
            Escribir("app.PR_Estudiantes_Reingresar", "Aviso", R.Entero("@Alu_Id", m.Alu_Id), R.Fecha("@Fecha", m.Fecha),
                     R.Texto("@Observacion", m.Observacion), R.Entero("@Usuario", m.Usuario));

        /// <summary>Niveles, grados y secciones para los filtros.</summary>
        [HttpGet("FiltrosAsync")]
        [RequierePantalla("Altas y bajas de alumnos|Retirar alumnos")]
        public Task<IActionResult> Filtros() => Lista("app.PR_Estudiantes_FiltrosUbicacion");

        [HttpGet("MovimientosAsync")]
        [RequierePantalla("Altas y bajas de alumnos|Retirar alumnos")]
        public Task<IActionResult> Movimientos(DateTime? desde = null, DateTime? hasta = null, int? nivId = null, int? cunId = null,
                                               int? secId = null, string? tipo = null, string? motivo = null) =>
            Lista("app.PR_Estudiantes_Movimientos", R.Fecha("@Desde", desde), R.Fecha("@Hasta", hasta), R.Entero("@Niv_Id", nivId),
                  R.Entero("@Cun_Id", cunId), R.Entero("@Sec_Id", secId), R.Ascii("@Tipo", tipo), R.Ascii("@Motivo", motivo));

        /// <summary>por = seccion | motivo | mes.</summary>
        [HttpGet("ResumenAsync")]
        [RequierePantalla("Altas y bajas de alumnos|Retirar alumnos")]
        public Task<IActionResult> Resumen(string por = "seccion", DateTime? desde = null, DateTime? hasta = null, int? nivId = null,
                                           int? cunId = null, int? secId = null) =>
            Lista("app.PR_Estudiantes_AltasBajas", R.Ascii("@Por", por), R.Fecha("@Desde", desde), R.Fecha("@Hasta", hasta),
                  R.Entero("@Niv_Id", nivId), R.Entero("@Cun_Id", cunId), R.Entero("@Sec_Id", secId));
    }

    // ───────────────────────────── Salud: vacunas, enfermería y medicación (script 126) ─────────────────────────────

    public class VacunaRequest
    {
        public int? Svc_Id { get; set; } public int Alu_Id { get; set; } public string? Svc_Vacuna { get; set; } public string? Svc_Dosis { get; set; }
        public DateTime? Svc_Fecha { get; set; } public string? Svc_Lote { get; set; } public string? Svc_Notas { get; set; } public int Usuario { get; set; }
    }
    public class VisitaRequest
    {
        public int? Sen_Id { get; set; } public int Alu_Id { get; set; } public DateTime? Sen_FechaHora { get; set; } public string? Sen_Motivo { get; set; }
        public string? Sen_Atencion { get; set; } public bool Sen_AvisoEncargado { get; set; } public string? Sen_AvisoDetalle { get; set; }
        public string? Sen_Atendio { get; set; } public int Usuario { get; set; }
    }
    public class MedicacionRequest
    {
        public int? Smd_Id { get; set; } public int Alu_Id { get; set; } public string? Smd_Medicamento { get; set; } public string? Smd_Dosis { get; set; }
        public string? Smd_Horario { get; set; } public DateTime? Smd_Desde { get; set; } public DateTime? Smd_Hasta { get; set; }
        public string? Smd_AutorizadoPor { get; set; } public string? Smd_Notas { get; set; } public int Usuario { get; set; }
    }
    public class QuitarSaludRequest { public int Id { get; set; } public int Alu_Id { get; set; } public int Usuario { get; set; } }

    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
    public class SaludAlumnoController : EstudiantesBase
    {
        private const string Ver = "Fichas de salud|Editar ficha de salud";
        public SaludAlumnoController(IEstudiantesRepository repo) : base(repo) { }

        [HttpGet("ResumenAsync")] [RequierePantalla(Ver)]
        public Task<IActionResult> Resumen(int aluId) => Lista("app.PR_Salud_Resumen", R.Entero("@Alu_Id", aluId));

        [HttpGet("VacunasAsync")] [RequierePantalla(Ver)]
        public Task<IActionResult> Vacunas(int aluId) => Lista("app.PR_Salud_Vacunas_List", R.Entero("@Alu_Id", aluId));

        [HttpGet("EnfermeriaAsync")] [RequierePantalla(Ver)]
        public Task<IActionResult> Enfermeria(int aluId) => Lista("app.PR_Salud_Enfermeria_List", R.Entero("@Alu_Id", aluId));

        [HttpGet("MedicacionAsync")] [RequierePantalla(Ver)]
        public Task<IActionResult> Medicacion(int aluId) => Lista("app.PR_Salud_Medicacion_List", R.Entero("@Alu_Id", aluId));

        [HttpPost("GuardarVacunaAsync")] [RequierePantalla("Editar ficha de salud")]
        public Task<IActionResult> GuardarVacuna([FromBody] VacunaRequest m) =>
            Escribir("app.PR_Salud_Vacunas_Guardar", "Id", R.Entero("@Svc_Id", m.Svc_Id), R.Entero("@Alu_Id", m.Alu_Id), R.Texto("@Svc_Vacuna", m.Svc_Vacuna),
                     R.Texto("@Svc_Dosis", m.Svc_Dosis), R.Fecha("@Svc_Fecha", m.Svc_Fecha), R.Texto("@Svc_Lote", m.Svc_Lote), R.Texto("@Svc_Notas", m.Svc_Notas),
                     R.Entero("@Usuario", m.Usuario));

        [HttpPost("QuitarVacunaAsync")] [RequierePantalla("Editar ficha de salud")]
        public Task<IActionResult> QuitarVacuna([FromBody] QuitarSaludRequest m) =>
            Escribir("app.PR_Salud_Vacunas_Quitar", "Id", R.Entero("@Svc_Id", m.Id), R.Entero("@Alu_Id", m.Alu_Id), R.Entero("@Usuario", m.Usuario));

        [HttpPost("GuardarVisitaAsync")] [RequierePantalla("Editar ficha de salud")]
        public Task<IActionResult> GuardarVisita([FromBody] VisitaRequest m) =>
            Escribir("app.PR_Salud_Enfermeria_Guardar", "Id", R.Entero("@Sen_Id", m.Sen_Id), R.Entero("@Alu_Id", m.Alu_Id), R.FechaHora("@Sen_FechaHora", m.Sen_FechaHora),
                     R.Texto("@Sen_Motivo", m.Sen_Motivo), R.Texto("@Sen_Atencion", m.Sen_Atencion), R.Booleano("@Sen_AvisoEncargado", m.Sen_AvisoEncargado),
                     R.Texto("@Sen_AvisoDetalle", m.Sen_AvisoDetalle), R.Texto("@Sen_Atendio", m.Sen_Atendio), R.Entero("@Usuario", m.Usuario));

        [HttpPost("QuitarVisitaAsync")] [RequierePantalla("Editar ficha de salud")]
        public Task<IActionResult> QuitarVisita([FromBody] QuitarSaludRequest m) =>
            Escribir("app.PR_Salud_Enfermeria_Quitar", "Id", R.Entero("@Sen_Id", m.Id), R.Entero("@Alu_Id", m.Alu_Id), R.Entero("@Usuario", m.Usuario));

        [HttpPost("GuardarMedicacionAsync")] [RequierePantalla("Editar ficha de salud")]
        public Task<IActionResult> GuardarMedicacion([FromBody] MedicacionRequest m) =>
            Escribir("app.PR_Salud_Medicacion_Guardar", "Id", R.Entero("@Smd_Id", m.Smd_Id), R.Entero("@Alu_Id", m.Alu_Id), R.Texto("@Smd_Medicamento", m.Smd_Medicamento),
                     R.Texto("@Smd_Dosis", m.Smd_Dosis), R.Texto("@Smd_Horario", m.Smd_Horario), R.Fecha("@Smd_Desde", m.Smd_Desde), R.Fecha("@Smd_Hasta", m.Smd_Hasta),
                     R.Texto("@Smd_AutorizadoPor", m.Smd_AutorizadoPor), R.Texto("@Smd_Notas", m.Smd_Notas), R.Entero("@Usuario", m.Usuario));

        [HttpPost("QuitarMedicacionAsync")] [RequierePantalla("Editar ficha de salud")]
        public Task<IActionResult> QuitarMedicacion([FromBody] QuitarSaludRequest m) =>
            Escribir("app.PR_Salud_Medicacion_Quitar", "Id", R.Entero("@Smd_Id", m.Id), R.Entero("@Alu_Id", m.Alu_Id), R.Entero("@Usuario", m.Usuario));
    }

    // ───────────────────────────── Disciplina: desgloses y aviso al encargado (script 127) ─────────────────────────────

    public class AvisoCasoRequest
    {
        public int Cas_Id { get; set; } public int Alu_Id { get; set; } public int? Enc_Id { get; set; }
        public string? Correo { get; set; } public string? Estado { get; set; } public int Usuario { get; set; }
    }

    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario", "usuId")]
    [DatoDelServidor(DatoUsuario.Empleado, "empId")]
    public class DisciplinaReportesController : EstudiantesBase
    {
        public DisciplinaReportesController(IEstudiantesRepository repo) : base(repo) { }

        /// <summary>por = tipo | estado | mes | seccion | alumno. Los casos reservados solo cuentan para quien puede verlos.</summary>
        [HttpGet("DesgloseAsync")]
        [RequierePantalla("Casos de disciplina")]
        [PermisoDelServidor("Ver casos reservados", "verReservados")]
        public Task<IActionResult> Desglose(string por = "tipo", DateTime? desde = null, DateTime? hasta = null, string? tipo = null,
                                            bool verReservados = false, int? usuId = null, int? empId = null) =>
            Lista("app.PR_Disciplina_Desglose", R.Ascii("@Por", por), R.Fecha("@Desde", desde), R.Fecha("@Hasta", hasta), R.Ascii("@Tipo", tipo),
                  R.Booleano("@VerReservados", verReservados), R.Entero("@Usu_Id", usuId), R.Entero("@Emp_Id", empId));

        /// <summary>Encargados con correo a quienes avisar de un caso (vacío si es reservado o de protección).</summary>
        [HttpGet("EncargadosAvisoAsync")]
        [RequierePantalla("Registrar caso de disciplina")]
        public Task<IActionResult> EncargadosAviso(int casId) => Lista("app.PR_Disciplina_EncargadosAviso", R.Entero("@Cas_Id", casId));

        [HttpPost("RegistrarAvisoAsync")]
        [RequierePantalla("Registrar caso de disciplina")]
        public Task<IActionResult> RegistrarAviso([FromBody] AvisoCasoRequest m) =>
            Escribir("app.PR_Disciplina_AvisoRegistrar", "Id", R.Entero("@Cas_Id", m.Cas_Id), R.Entero("@Alu_Id", m.Alu_Id), R.Entero("@Enc_Id", m.Enc_Id),
                     R.Texto("@Correo", m.Correo), R.Ascii("@Estado", m.Estado), R.Entero("@Usuario", m.Usuario));

        /// <summary>Avisos ya enviados de un caso (solo existen para casos de conducta no reservados).</summary>
        [HttpGet("AvisosAsync")]
        [RequierePantalla("Casos de disciplina")]
        public Task<IActionResult> Avisos(int casId) => Lista("app.PR_Disciplina_AvisosList", R.Entero("@Cas_Id", casId));
    }

    // ───────────────────────────── Mensajes con hilo (script 127) ─────────────────────────────

    public class MensajeNuevoRequest { public int Alu_Id { get; set; } public string? Asunto { get; set; } public string? Contenido { get; set; } public int Usuario { get; set; } }
    public class MensajeRespuestaRequest { public int Msg_Id { get; set; } public string? Contenido { get; set; } public int Usuario { get; set; } }
    public class MensajeQuitarRequest { public int Msg_Id { get; set; } public int Usuario { get; set; } }

    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
    public class MensajesHiloController : EstudiantesBase
    {
        private const string Pantalla = "Mensajes a Encargados";
        public MensajesHiloController(IEstudiantesRepository repo) : base(repo) { }

        [HttpGet("HilosAsync")] [RequierePantalla(Pantalla)]
        public Task<IActionResult> Hilos(int? aluId = null, bool soloSinLeer = false) =>
            Lista("app.PR_Estudiantes_Hilos_List", R.Entero("@Alu_Id", aluId), R.Booleano("@SoloSinLeer", soloSinLeer));

        /// <summary>El hilo completo; deja leídas las respuestas de la familia.</summary>
        [HttpGet("HiloAsync")] [RequierePantalla(Pantalla)]
        public Task<IActionResult> Hilo(int msgId) =>
            Lista("app.PR_Estudiantes_Hilo_Find", R.Entero("@Msg_Id", msgId), R.Booleano("@Marcar", true));

        [HttpGet("DestinatariosAsync")] [RequierePantalla(Pantalla)]
        public Task<IActionResult> Destinatarios(int aluId) => Lista("app.PR_Estudiantes_Mensaje_Destinatarios", R.Entero("@Alu_Id", aluId));

        [HttpPost("NuevoAsync")] [RequierePantalla(Pantalla)]
        public Task<IActionResult> Nuevo([FromBody] MensajeNuevoRequest m) =>
            Escribir("app.PR_Estudiantes_Mensaje_Nuevo", "Msg_Id", R.Entero("@Alu_Id", m.Alu_Id), R.Texto("@Asunto", m.Asunto),
                     R.Texto("@Contenido", m.Contenido), R.Entero("@Usuario", m.Usuario));

        [HttpPost("ResponderAsync")] [RequierePantalla(Pantalla)]
        public Task<IActionResult> Responder([FromBody] MensajeRespuestaRequest m) =>
            Escribir("app.PR_Estudiantes_Mensaje_Responder", "Msg_Id", R.Entero("@Msg_Id", m.Msg_Id), R.Texto("@Contenido", m.Contenido), R.Entero("@Usuario", m.Usuario));

        [HttpPost("QuitarAsync")] [RequierePantalla(Pantalla)]
        public Task<IActionResult> Quitar([FromBody] MensajeQuitarRequest m) =>
            Escribir("app.PR_Estudiantes_Hilo_Quitar", null, R.Entero("@Msg_Id", m.Msg_Id), R.Entero("@Usuario", m.Usuario));
    }

    // ───────────────────────────── Portal de padres: mensajes y adjuntos (script 127) ─────────────────────────────

    public class PortalMensajeRespuestaRequest { public int Usuario { get; set; } public int Msg_Id { get; set; } public string? Contenido { get; set; } }

    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "usuId", "Usuario")]
    public class PortalFamiliaController : EstudiantesBase
    {
        private const string Portal = "Portal de padres";
        public PortalFamiliaController(IEstudiantesRepository repo) : base(repo) { }

        [HttpGet("MensajesAsync")] [RequierePantalla(Portal)]
        public Task<IActionResult> Mensajes(int usuId, int aluId) => Lista("app.PR_Portal_Mensajes_List", R.Entero("@Usu_Id", usuId), R.Entero("@Alu_Id", aluId));

        [HttpGet("MensajeHiloAsync")] [RequierePantalla(Portal)]
        public Task<IActionResult> MensajeHilo(int usuId, int msgId) => Lista("app.PR_Portal_Mensaje_Hilo", R.Entero("@Usu_Id", usuId), R.Entero("@Msg_Id", msgId));

        [HttpPost("MensajeResponderAsync")] [RequierePantalla(Portal)]
        public Task<IActionResult> MensajeResponder([FromBody] PortalMensajeRespuestaRequest m) =>
            Escribir("app.PR_Portal_Mensaje_Responder", "Msg_Id", R.Entero("@Usu_Id", m.Usuario), R.Entero("@Msg_Id", m.Msg_Id), R.Texto("@Contenido", m.Contenido));

        [HttpGet("MensajeAdjuntosAsync")] [RequierePantalla(Portal)]
        public Task<IActionResult> MensajeAdjuntos(int usuId, int msgId) => Lista("app.PR_Portal_MensajeAdjuntos", R.Entero("@Usu_Id", usuId), R.Entero("@Msg_Id", msgId));

        [HttpGet("AnunciosAdjuntosAsync")] [RequierePantalla(Portal)]
        public Task<IActionResult> AnunciosAdjuntos(int usuId) => Lista("app.PR_Portal_AnunciosAdjuntos", R.Entero("@Usu_Id", usuId));

        /// <summary>Ruta y nombre de un adjunto (de anuncio o de mensaje) solo si la familia puede verlo.</summary>
        [HttpGet("AdjuntoAsync")] [RequierePantalla(Portal)]
        public Task<IActionResult> Adjunto(int usuId, int adjId) => Lista("app.PR_Portal_AdjuntoFamilia", R.Entero("@Usu_Id", usuId), R.Entero("@Adj_Id", adjId));
    }

    // ───────────────────────────── Pre-inscripción en línea e invitaciones (script 128) ─────────────────────────────

    public class PreinscripcionRequest
    {
        public string? Ip { get; set; }
        public int Ani_Id { get; set; } public int Cun_Id { get; set; }
        public string? Asp_Nombres { get; set; } public string? Asp_Apellidos { get; set; } public string? Asp_Identidad { get; set; }
        public DateTime? Asp_FechaNacimiento { get; set; } public string? Asp_Sexo { get; set; } public string? Asp_EscuelaProcedencia { get; set; }
        public string? Asp_EncargadoNombre { get; set; } public int? Par_Id { get; set; } public string? Asp_EncargadoTelefono { get; set; }
        public string? Asp_EncargadoCorreo { get; set; } public string? Asp_Notas { get; set; }
    }
    public class IpRequest { public string? Ip { get; set; } }
    public class RevisarRequest { public int Asp_Id { get; set; } public int Usuario { get; set; } }

    [ApiController]
    [Route("api/v1/[controller]")]
    [DatoDelServidor(DatoUsuario.Usuario, "Usuario")]
    public class PreinscripcionController : EstudiantesBase
    {
        public PreinscripcionController(IEstudiantesRepository repo) : base(repo) { }

        // ── Sin sesión (formulario público; solo piden la llave del ADM) ──

        [HttpGet("OpcionesAsync")]
        public Task<IActionResult> Opciones() => Lista("app.PR_Publico_Preinscripcion_Opciones");

        [HttpPost("EnviarAsync")]
        public Task<IActionResult> Enviar([FromBody] PreinscripcionRequest m) =>
            Escribir("app.PR_Publico_Preinscripcion_Guardar", "Asp_Id", R.Ascii("@Ip", m.Ip), R.Entero("@Ani_Id", m.Ani_Id), R.Entero("@Cun_Id", m.Cun_Id),
                     R.Texto("@Asp_Nombres", m.Asp_Nombres), R.Texto("@Asp_Apellidos", m.Asp_Apellidos), R.Ascii("@Asp_Identidad", m.Asp_Identidad),
                     R.Fecha("@Asp_FechaNacimiento", m.Asp_FechaNacimiento), R.Ascii("@Asp_Sexo", m.Asp_Sexo), R.Texto("@Asp_EscuelaProcedencia", m.Asp_EscuelaProcedencia),
                     R.Texto("@Asp_EncargadoNombre", m.Asp_EncargadoNombre), R.Entero("@Par_Id", m.Par_Id), R.Ascii("@Asp_EncargadoTelefono", m.Asp_EncargadoTelefono),
                     R.Texto("@Asp_EncargadoCorreo", m.Asp_EncargadoCorreo), R.Texto("@Asp_Notas", m.Asp_Notas));

        [HttpPost("TrampaAsync")]
        public Task<IActionResult> Trampa([FromBody] IpRequest m) => Escribir("app.PR_Publico_Preinscripcion_Trampa", null, R.Ascii("@Ip", m.Ip));

        // ── Con sesión (Secretaría) ──

        [HttpGet("PendientesAsync")]
        [RequierePantalla("Lista de espera")]
        public Task<IActionResult> Pendientes() => Lista("app.PR_Estudiantes_PreinscripcionesPendientes");

        [HttpGet("OrigenAsync")]
        [RequierePantalla("Lista de espera")]
        public Task<IActionResult> Origen(int aspId) => Lista("app.PR_Estudiantes_AspiranteOrigen", R.Entero("@Asp_Id", aspId));

        [HttpPost("RevisarAsync")]
        [RequierePantalla("Gestionar lista de espera")]
        public Task<IActionResult> Revisar([FromBody] RevisarRequest m) =>
            Escribir("app.PR_Estudiantes_PreinscripcionRevisar", null, R.Entero("@Asp_Id", m.Asp_Id), R.Entero("@Usuario", m.Usuario));
    }

    [ApiController]
    [Route("api/v1/[controller]")]
    public class InvitacionesCorreoController : EstudiantesBase
    {
        public InvitacionesCorreoController(IEstudiantesRepository repo) : base(repo) { }

        /// <summary>Nombre y correo del encargado, para mandarle su invitación al portal.</summary>
        [HttpGet("EncargadoAsync")]
        [RequierePantalla("Invitaciones al portal")]
        public Task<IActionResult> Encargado(int encId) => Lista("app.PR_Estudiantes_EncargadoCorreo", R.Entero("@Enc_Id", encId));
    }
}
