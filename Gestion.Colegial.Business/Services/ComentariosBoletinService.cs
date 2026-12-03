using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using System.Collections.Generic;
using System.Threading.Tasks;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Comentarios del docente en el boletín (script 102). El alcance (el docente solo en sus
    /// horarios; el comentario general solo el docente guía), el parcial cerrado, el máximo de códigos
    /// y el largo del texto los valida el procedimiento; aquí solo se repiten las reglas de forma.
    /// </summary>
    public class ComentariosBoletinService : IComentariosBoletinService
    {
        private readonly IComentariosBoletinRepository _r;
        public ComentariosBoletinService(IComentariosBoletinRepository r) { _r = r; }

        private static Answer Revisar(Answer a)
        {
            if (a.Access) { a.Message = MessageShow.Error; Logs.Error(a); }
            return a;
        }

        /// <summary>Un error de validación del procedimiento (THROW 50000-50099) llega tal cual; otro se registra y se generaliza.</summary>
        private static Answer Escritura(Answer a, string general)
        {
            if (a.Access)
            {
                string? validacion = EventosCalendarioService.MensajeDeValidacionSql(a);
                if (validacion == null) Logs.Error(a);
                a.Message = validacion ?? general;
            }
            return a;
        }

        private static Answer Rechazo(string mensaje) => new Answer { Access = true, Message = mensaje, Data = "" };
        private static Answer Vacia() => new Answer { Access = false, Data = new List<object>() };

        public async Task<Answer> Banco(bool soloActivos) => Revisar(await _r.Banco(soloActivos));
        public async Task<Answer> Categorias() => Revisar(await _r.Categorias());
        public async Task<Answer> Config() => Revisar(await _r.Config());

        public async Task<Answer> CategoriaGuardar(int? ccaId, string? nombre, int orden, int usuId) =>
            string.IsNullOrWhiteSpace(nombre) ? Rechazo("Escriba el nombre de la categoría.")
            : Escritura(await _r.CategoriaGuardar(ccaId > 0 ? ccaId : null, nombre.Trim(), orden, usuId), "No se pudo guardar la categoría.");

        public async Task<Answer> CategoriaEliminar(int ccaId, int usuId) =>
            ccaId > 0 ? Escritura(await _r.CategoriaEliminar(ccaId, usuId), "No se pudo borrar la categoría.") : Rechazo("No llegó la categoría.");

        public async Task<Answer> BancoGuardar(int? cboId, int ccaId, string? codigo, string? texto, bool esActivo, int usuId)
        {
            if (string.IsNullOrWhiteSpace(codigo)) return Rechazo("Escriba el código del comentario.");
            if (string.IsNullOrWhiteSpace(texto)) return Rechazo("Escriba el texto del comentario.");
            if (ccaId <= 0) return Rechazo("Elija la categoría del comentario.");
            return Escritura(await _r.BancoGuardar(cboId > 0 ? cboId : null, ccaId, codigo.Trim(), texto.Trim(), esActivo, usuId),
                             "No se pudo guardar el comentario del banco.");
        }

        public async Task<Answer> BancoEliminar(int cboId, int usuId) =>
            cboId > 0 ? Escritura(await _r.BancoEliminar(cboId, usuId), "No se pudo borrar el comentario del banco.") : Rechazo("No llegó el comentario.");

        public async Task<Answer> ConfigGuardar(int maxCodigos, int usuId) =>
            Escritura(await _r.ConfigGuardar(maxCodigos, usuId), "No se pudo guardar la configuración.");

        public async Task<Answer> Materia(int horId, int pacId, int usuId) =>
            horId > 0 && pacId > 0 ? Escritura(await _r.Materia(horId, pacId, usuId), "No se pudo cargar la lista de alumnos.") : Vacia();

        public async Task<Answer> Secciones(int usuId) => usuId > 0 ? Revisar(await _r.Secciones(usuId)) : Vacia();

        public async Task<Answer> General(int seaId, int semId, int pacId, int usuId) =>
            seaId > 0 && semId > 0 && pacId > 0 ? Escritura(await _r.General(seaId, semId, pacId, usuId), "No se pudo cargar la lista de alumnos.") : Vacia();

        public async Task<Answer> Guardar(int aluId, int? horId, int? seaId, int? semId, int pacId, string? codigos, string? texto, int usuId)
        {
            if (aluId <= 0 || pacId <= 0) return Rechazo("Falta el alumno o el parcial.");
            if (usuId <= 0) return Rechazo("No se pudo identificar su cuenta.");
            if ((texto ?? "").Trim().Length > 250) return Rechazo("El texto libre del comentario admite hasta 250 letras.");
            return Escritura(await _r.Guardar(aluId, horId > 0 ? horId : null, seaId > 0 ? seaId : null, semId > 0 ? semId : null,
                                              pacId, codigos ?? "", texto ?? "", usuId),
                             "No se pudo guardar el comentario.");
        }

        public async Task<Answer> Alumno(int aluId, int anio) => aluId > 0 && anio > 0 ? Revisar(await _r.Alumno(aluId, anio)) : Vacia();

        public async Task<Answer> Portal(int usuId, int aluId, int? anio) =>
            usuId > 0 && aluId > 0 ? Revisar(await _r.Portal(usuId, aluId, anio)) : Vacia();
    }
}
