using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;
using System.Threading.Tasks;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>Correo saliente, adjuntos, enlaces de cuenta, accesos y sesiones (scripts 110 y 111).</summary>
    public interface ICuentasRepository
    {
        // Correo
        Task<Answer> CorreoInsert(string para, string asunto, string? cuerpo, string estado, string? error, string? origen, int? usuId, bool sensible);
        Task<Answer> CorreoList(string? estado, int top);
        Task<Answer> CorreoFind(int id);
        Task<Answer> CorreoActualizar(int id, string estado, string? error);
        // Adjuntos
        Task<Answer> AdjuntoInsert(string entidad, int entidadId, string nombre, string ruta, string tipo, int tamano, int usuId);
        Task<Answer> AdjuntoList(string entidad, int entidadId);
        Task<Answer> AdjuntoFind(int id);
        Task<Answer> AdjuntoRemove(int id);
        // Enlaces
        Task<Answer> BuscarParaRecuperar(string identificador);
        Task<Answer> DatosUsuario(int usuId);
        Task<Answer> DatosEmpleado(int empId);
        Task<Answer> TokenCrear(string tipo, string hash, int horas, int? usuId, int? empId, int? rolId, int? actor);
        Task<Answer> TokenConsultar(string hash);
        Task<Answer> TokenUsar(int tokId);
        // Accesos y sesiones
        Task<Answer> AccesoRegistrar(string usuario, int? usuId, string? ip, string resultado, string? motivo, string? navegador);
        Task<Answer> AccesoList(DateTime? desde, DateTime? hasta, string? usuario, string? resultado, int top);
        Task<Answer> SesionAbrir(int usuId, string? ip, string? navegador);
        Task<Answer> SesionCerrarPropia(int sesId, int usuId);
        Task<Answer> SesionCerrarAjena(int sesId, int actor, string? ip);
        // Usuarios
        Task<Answer> Bloquear(int usuId, bool bloquear, int actor, string? ip);
        // Bitácora
        Task<Answer> BitacoraBuscar(DateTime? desde, DateTime? hasta, int? usuId, string? accion, int top);
        Task<Answer> BitacoraAcciones();
        // Notificaciones y perfil
        Task<Answer> NotificacionesMarcarTodas(int usuId);
        Task<Answer> PerIdDeUsuario(int usuId);
        Task<Answer> PerfilImagen(int usuId, string? imagen);
    }

    public class CuentasRepository : RepositoryBase, ICuentasRepository
    {
        private static SqlParameter Entero(string n, int? v) => new() { ParameterName = n, DbType = DbType.Int32, Value = (object?)v ?? DBNull.Value };
        private static SqlParameter Texto(string n, string? v) => new() { ParameterName = n, DbType = DbType.String, Value = (object?)v ?? DBNull.Value };
        private static SqlParameter Ascii(string n, string? v) => new() { ParameterName = n, DbType = DbType.AnsiString, Value = (object?)v ?? DBNull.Value };
        private static SqlParameter Bit(string n, bool v) => new() { ParameterName = n, DbType = DbType.Boolean, Value = v };
        private static SqlParameter Fecha(string n, DateTime? v) => new() { ParameterName = n, DbType = DbType.Date, Value = (object?)v?.Date ?? DBNull.Value };

        // ───── Correo ─────
        public Task<Answer> CorreoInsert(string para, string asunto, string? cuerpo, string estado, string? error, string? origen, int? usuId, bool sensible) =>
            Search<IdNuevoResult>("app.PR_tbCorreosSalida_Insert", new[] { Texto("@Para", para), Texto("@Asunto", asunto), Texto("@Cuerpo", cuerpo),
                Ascii("@Estado", estado), Texto("@Error", error), Texto("@Origen", origen), Entero("@Usu_Id", usuId), Bit("@Sensible", sensible) });

        public Task<Answer> CorreoList(string? estado, int top) =>
            SearchAll<CorreoSalidaResult>("app.PR_tbCorreosSalida_List", new[] { Ascii("@Estado", estado), Entero("@Top", top) });

        public Task<Answer> CorreoFind(int id) =>
            SearchAll<CorreoSalidaResult>("app.PR_tbCorreosSalida_Find", new[] { Entero("@Cor_Id", id) });

        public Task<Answer> CorreoActualizar(int id, string estado, string? error) =>
            Search<PR_FilasResult>("app.PR_tbCorreosSalida_Actualizar", new[] { Entero("@Cor_Id", id), Ascii("@Estado", estado), Texto("@Error", error) });

        // ───── Adjuntos ─────
        public Task<Answer> AdjuntoInsert(string entidad, int entidadId, string nombre, string ruta, string tipo, int tamano, int usuId) =>
            Search<IdNuevoResult>("app.PR_tbAdjuntos_Insert", new[] { Ascii("@Entidad", entidad), Entero("@EntidadId", entidadId), Texto("@Nombre", nombre),
                Texto("@Ruta", ruta), Ascii("@Tipo", tipo), Entero("@Tamano", tamano), Entero("@Usu_Id", usuId) });

        public Task<Answer> AdjuntoList(string entidad, int entidadId) =>
            SearchAll<AdjuntoResult>("app.PR_tbAdjuntos_ListByEntidad", new[] { Ascii("@Entidad", entidad), Entero("@EntidadId", entidadId) });

        public Task<Answer> AdjuntoFind(int id) =>
            SearchAll<AdjuntoResult>("app.PR_tbAdjuntos_Find", new[] { Entero("@Adj_Id", id) });

        public Task<Answer> AdjuntoRemove(int id) =>
            Search<PR_FilasResult>("app.PR_tbAdjuntos_Remove", new[] { Entero("@Adj_Id", id) });

        // ───── Enlaces de cuenta ─────
        public Task<Answer> BuscarParaRecuperar(string identificador) =>
            SearchAll<CuentaEnlaceResult>("seguridad.PR_Cuentas_BuscarParaRecuperar", new[] { Texto("@Identificador", identificador) });

        public Task<Answer> DatosUsuario(int usuId) =>
            SearchAll<CuentaEnlaceResult>("seguridad.PR_Cuentas_DatosUsuario", new[] { Entero("@Usu_Id", usuId) });

        public Task<Answer> DatosEmpleado(int empId) =>
            SearchAll<EmpleadoInvitarResult>("seguridad.PR_Cuentas_DatosEmpleado", new[] { Entero("@Emp_Id", empId) });

        public Task<Answer> TokenCrear(string tipo, string hash, int horas, int? usuId, int? empId, int? rolId, int? actor) =>
            Search<IdNuevoResult>("seguridad.PR_tbTokensCuenta_Crear", new[] { Ascii("@Tipo", tipo), Ascii("@Hash", hash), Entero("@Horas", horas),
                Entero("@Usu_Id", usuId), Entero("@Emp_Id", empId), Entero("@Rol_Id", rolId), Entero("@Actor", actor) });

        public Task<Answer> TokenConsultar(string hash) =>
            SearchAll<TokenCuentaResult>("seguridad.PR_tbTokensCuenta_Consultar", new[] { Ascii("@Hash", hash) });

        public Task<Answer> TokenUsar(int tokId) =>
            Search<PR_FilasResult>("seguridad.PR_tbTokensCuenta_Usar", new[] { Entero("@Tok_Id", tokId) });

        // ───── Accesos y sesiones ─────
        public Task<Answer> AccesoRegistrar(string usuario, int? usuId, string? ip, string resultado, string? motivo, string? navegador) =>
            Search<PR_FilasResult>("seguridad.PR_tbAccesos_Registrar", new[] { Texto("@Usuario", usuario), Entero("@Usu_Id", usuId), Ascii("@Ip", ip),
                Ascii("@Resultado", resultado), Texto("@Motivo", motivo), Texto("@navegador", navegador) });

        public Task<Answer> AccesoList(DateTime? desde, DateTime? hasta, string? usuario, string? resultado, int top) =>
            SearchAll<AccesoResult>("seguridad.PR_tbAccesos_List", new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta), Texto("@Usuario", usuario),
                Ascii("@Resultado", resultado), Entero("@Top", top) });

        public Task<Answer> SesionAbrir(int usuId, string? ip, string? navegador) =>
            Search<IdNuevoResult>("seguridad.PR_tbSesiones_Abrir", new[] { Entero("@Usu_Id", usuId), Ascii("@Ip", ip), Texto("@UserAgent", navegador) });

        public Task<Answer> SesionCerrarPropia(int sesId, int usuId) =>
            Search<PR_FilasResult>("seguridad.PR_tbSesiones_CerrarPropia", new[] { Entero("@Ses_Id", sesId), Entero("@Usu_Id", usuId) });

        public Task<Answer> SesionCerrarAjena(int sesId, int actor, string? ip) =>
            Search<UsuarioIdResult>("seguridad.PR_SesionesActivas_Cerrar", new[] { Entero("@Ses_Id", sesId), Entero("@Actor", actor), Ascii("@Ip", ip) });

        // ───── Usuarios ─────
        public Task<Answer> Bloquear(int usuId, bool bloquear, int actor, string? ip) =>
            Search<PR_FilasResult>("seguridad.PR_tbUsuarios_Bloquear", new[] { Entero("@Usu_Id", usuId), Bit("@Bloquear", bloquear), Entero("@Actor", actor), Ascii("@Ip", ip) });

        // ───── Bitácora ─────
        public Task<Answer> BitacoraBuscar(DateTime? desde, DateTime? hasta, int? usuId, string? accion, int top) =>
            SearchAll<BitacoraBusquedaResult>("seguridad.PR_tbBitacora_Buscar", new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta), Entero("@Usu_Id", usuId),
                Ascii("@Accion", accion), Entero("@Top", top) });

        public Task<Answer> BitacoraAcciones() =>
            SearchAll<BitacoraAccionResult>("seguridad.PR_tbBitacora_Acciones", Array.Empty<SqlParameter>());

        // ───── Notificaciones y perfil ─────
        public Task<Answer> NotificacionesMarcarTodas(int usuId) =>
            Search<PR_FilasResult>("app.PR_tbNotificaciones_MarcarTodas", new[] { Entero("@Usu_Id", usuId) });

        public Task<Answer> PerIdDeUsuario(int usuId) =>
            SearchAll<PerIdResult>("app.PR_tbPersonas_PerIdDeUsuario", new[] { Entero("@Usu_Id", usuId) });

        public Task<Answer> PerfilImagen(int usuId, string? imagen) =>
            Search<PerIdResult>("app.PR_tbPersonas_ImagenPerfil", new[] { Entero("@Usu_Id", usuId), Ascii("@Imagen", imagen) });
    }
}
