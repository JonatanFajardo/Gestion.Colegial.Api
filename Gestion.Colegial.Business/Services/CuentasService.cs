using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.Business.Seguridad;
using Gestion.Colegial.DataAccess.Repositories;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>Enlace de un solo uso para una cuenta; el ADM lo manda por correo.</summary>
    public record EnlaceCuenta(int UsuId, string Usuario, string? Nombre, string? Correo, string Token);

    /// <summary>Qué es un enlace (sin gastarlo): lo usa la pantalla que lo recibe.</summary>
    public record EnlaceInfo(bool Valido, string? Tipo, string? Usuario, string? Nombre);

    public record ResultadoCuenta(bool Ok, string? Mensaje, string? Nombre = null, string? Correo = null, string? Token = null);

    public interface ICuentasService
    {
        Task<List<EnlaceCuenta>> SolicitarRecuperacion(string identificador);
        Task<ResultadoCuenta> EnlaceParaUsuario(int usuId, int actor);
        Task<ResultadoCuenta> Invitar(int empId, int rolId, int actor);
        Task<EnlaceInfo> Validar(string token);
        Task<ResultadoCuenta> RestablecerConToken(string token, string contrasena, string? ip);
        Task<ResultadoCuenta> ActivarInvitacion(string token, string usuario, string contrasena);
        Task<ResultadoCuenta> Bloquear(int usuId, bool bloquear, int actor, string? ip);
    }

    public class CuentasService : ICuentasService
    {
        private const int HorasRecuperar = 1;
        private const int HorasRestablecerAdmin = 24;
        private const int HorasInvitacion = 72;
        private const int MaxEnlacesPorHora = 3;

        private readonly ICuentasRepository _repo;
        private readonly IUsuarioService _usuarios;

        public CuentasService(ICuentasRepository repo, IUsuarioService usuarios)
        {
            _repo = repo;
            _usuarios = usuarios;
        }

        /// <summary>Texto al azar de 43 caracteres (256 bits) que viaja en el enlace; en la base solo queda su huella.</summary>
        private static string NuevoToken() =>
            Convert.ToBase64String(RandomNumberGenerator.GetBytes(32)).Replace('+', '-').Replace('/', '_').TrimEnd('=');

        private static string Huella(string token) =>
            Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token.Trim()))).ToLowerInvariant();

        private static List<T> Lista<T>(Answer a) =>
            !a.Access && a.Data is List<T> l ? l : new List<T>();

        // ───────── Recuperar contraseña (anónimo) ─────────
        public async Task<List<EnlaceCuenta>> SolicitarRecuperacion(string identificador)
        {
            var enlaces = new List<EnlaceCuenta>();
            identificador = (identificador ?? "").Trim();
            if (identificador.Length < 3 || identificador.Length > 150) return enlaces;

            foreach (var c in Lista<CuentaEnlaceResult>(await _repo.BuscarParaRecuperar(identificador)))
            {
                // Sin correo no hay a dónde mandarlo; y no se manda más de MaxEnlacesPorHora por cuenta (evita llenar su bandeja).
                if (string.IsNullOrWhiteSpace(c.Correo) || c.Recientes >= MaxEnlacesPorHora) continue;
                string token = NuevoToken();
                Answer a = await _repo.TokenCrear("Recuperar", Huella(token), HorasRecuperar, c.Usu_Id, null, null, null);
                if (a.Access) { Logs.Error(a); continue; }
                enlaces.Add(new EnlaceCuenta(c.Usu_Id, c.Usu_Name, c.Nombre, c.Correo!.Trim(), token));
            }
            return enlaces;
        }

        // ───────── Restablecer desde Usuarios (administrador) ─────────
        public async Task<ResultadoCuenta> EnlaceParaUsuario(int usuId, int actor)
        {
            var cuenta = Lista<CuentaEnlaceResult>(await _repo.DatosUsuario(usuId)).FirstOrDefault();
            if (cuenta == null) return new ResultadoCuenta(false, "No se encontró el usuario.");

            string token = NuevoToken();
            Answer a = await _repo.TokenCrear("Recuperar", Huella(token), HorasRestablecerAdmin, usuId, null, null, actor);
            if (a.Access) { Logs.Error(a); return new ResultadoCuenta(false, "No se pudo crear el enlace."); }
            return new ResultadoCuenta(true, null, cuenta.Nombre ?? cuenta.Usu_Name, cuenta.Correo?.Trim(), token);
        }

        // ───────── Invitar a un empleado ─────────
        public async Task<ResultadoCuenta> Invitar(int empId, int rolId, int actor)
        {
            var emp = Lista<EmpleadoInvitarResult>(await _repo.DatosEmpleado(empId)).FirstOrDefault();
            if (emp == null) return new ResultadoCuenta(false, "No se encontró el empleado.");
            if (emp.Cuentas > 0) return new ResultadoCuenta(false, "Ese empleado ya tiene una cuenta.");
            if (string.IsNullOrWhiteSpace(emp.Correo)) return new ResultadoCuenta(false, "El empleado no tiene correo registrado. Agréguelo en su ficha.");

            string token = NuevoToken();
            Answer a = await _repo.TokenCrear("Invitacion", Huella(token), HorasInvitacion, null, empId, rolId, actor);
            if (a.Access) { Logs.Error(a); return new ResultadoCuenta(false, "No se pudo crear la invitación."); }
            return new ResultadoCuenta(true, null, emp.Nombre, emp.Correo!.Trim(), token);
        }

        // ───────── Pantallas que reciben el enlace ─────────
        private async Task<TokenCuentaResult?> Buscar(string? token)
        {
            if (string.IsNullOrWhiteSpace(token) || token.Length > 100) return null;
            var t = Lista<TokenCuentaResult>(await _repo.TokenConsultar(Huella(token))).FirstOrDefault();
            return t is { Vigente: 1, CuentaHabilitada: 1 } ? t : null;
        }

        public async Task<EnlaceInfo> Validar(string token)
        {
            var t = await Buscar(token);
            return t == null ? new EnlaceInfo(false, null, null, null) : new EnlaceInfo(true, t.Tok_Tipo, t.Usu_Name, null);
        }

        public async Task<ResultadoCuenta> RestablecerConToken(string token, string contrasena, string? ip)
        {
            const string vencido = "El enlace ya no sirve: venció o ya se usó. Pida uno nuevo.";
            var t = await Buscar(token);
            if (t == null || t.Tok_Tipo != "Recuperar" || t.Usu_Id == null) return new ResultadoCuenta(false, vencido);

            string? problema = Contrasenas.Validar(contrasena, t.Usu_Name);
            if (problema != null) return new ResultadoCuenta(false, problema);

            // Se gasta primero: dos peticiones a la vez no pueden usar el mismo enlace.
            var usado = (await _repo.TokenUsar(t.Tok_Id)).Data as PR_FilasResult;
            if (usado is not { Filas: > 0 }) return new ResultadoCuenta(false, vencido);

            Answer g = await _usuarios.GuardarContrasenaAsync(t.Usu_Id.Value, t.Usu_Name ?? "", contrasena, t.Usu_Id, "Contraseña restablecida con enlace", ip);
            return g.Access ? new ResultadoCuenta(false, g.Message) : new ResultadoCuenta(true, "Contraseña actualizada.");
        }

        public async Task<ResultadoCuenta> ActivarInvitacion(string token, string usuario, string contrasena)
        {
            const string vencido = "La invitación ya no sirve: venció o ya se usó. Pida otra al administrador.";
            var t = await Buscar(token);
            if (t == null || t.Tok_Tipo != "Invitacion" || t.Emp_Id == null || t.Rol_Id == null) return new ResultadoCuenta(false, vencido);

            usuario = (usuario ?? "").Trim();
            string? problema = NombresUsuario.Validar(usuario) ?? Contrasenas.Validar(contrasena, usuario);
            if (problema != null) return new ResultadoCuenta(false, problema);

            var emp = Lista<EmpleadoInvitarResult>(await _repo.DatosEmpleado(t.Emp_Id.Value)).FirstOrDefault();
            if (emp == null || emp.Cuentas > 0) return new ResultadoCuenta(false, "Ese empleado ya tiene una cuenta.");

            var existe = await _usuarios.Exist(usuario);
            if (!existe.Access && existe.Data != null) return new ResultadoCuenta(false, "Ese nombre de usuario ya está en uso. Elija otro.");

            var usado = (await _repo.TokenUsar(t.Tok_Id)).Data as PR_FilasResult;
            if (usado is not { Filas: > 0 }) return new ResultadoCuenta(false, vencido);

            Answer c = await _usuarios.Create(new tbUsuarios { Usu_Name = usuario, Usu_Contraseña = contrasena, Rol_Id = t.Rol_Id.Value, Emp_Id = t.Emp_Id.Value, Usu_EsActivo = true });
            return c.Access ? new ResultadoCuenta(false, "No se pudo crear la cuenta. Intente de nuevo o pida otra invitación.")
                            : new ResultadoCuenta(true, "Cuenta creada. Ya puede iniciar sesión.");
        }

        public async Task<ResultadoCuenta> Bloquear(int usuId, bool bloquear, int actor, string? ip)
        {
            if (usuId == actor) return new ResultadoCuenta(false, "No puede bloquear su propia cuenta.");
            var r = (await _repo.Bloquear(usuId, bloquear, actor, ip)).Data as PR_FilasResult;
            return r is { Filas: > 0 }
                ? new ResultadoCuenta(true, bloquear ? "Usuario bloqueado: ya no puede entrar y se cerraron sus sesiones." : "Usuario desbloqueado.")
                : new ResultadoCuenta(false, "No se pudo cambiar el estado del usuario.");
        }
    }
}
