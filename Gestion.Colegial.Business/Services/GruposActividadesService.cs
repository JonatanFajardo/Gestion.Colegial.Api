using Gestion.Colegial.Business.Extensions;
using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Grupos y actividades: clubes, equipos, bandas y comités del año, con sus miembros y la
    /// elegibilidad (reglas por grupo). Las reglas y el alcance (el docente responsable solo ve y
    /// gestiona los suyos) las aplican los procedimientos; aquí se repiten las de forma.
    /// </summary>
    public class GruposActividadesService : IGruposActividadesService
    {
        private static readonly string[] Tipos = { "club", "deporte", "arte", "comite", "otro" };
        private static readonly string[] Papeles = { "miembro", "capitan", "suplente", "otro" };

        private readonly IGruposActividadesRepository _repository;

        public GruposActividadesService(IGruposActividadesRepository repository)
        {
            _repository = repository;
        }

        private static Answer Revisar(Answer answer)
        {
            if (answer.Access)
            {
                answer.Message = MessageShow.Error;
                Logs.Error(answer);
            }
            return answer;
        }

        private static Answer Rechazo(string mensaje) => new Answer { Access = true, Message = mensaje, Data = "" };

        private static Answer Vacia() => new Answer { Access = false, Data = new List<object>() };

        /// <summary>Un error de validación del procedimiento (THROW 50000-50099) llega tal cual; otro se registra y se generaliza.</summary>
        private static Answer Escritura(Answer answer, string general)
        {
            if (answer.Access)
            {
                string? validacion = EventosCalendarioService.MensajeDeValidacionSql(answer);
                if (validacion == null) Logs.Error(answer);
                answer.Message = validacion ?? general;
            }
            return answer;
        }

        public async Task<Answer> Anios() => Revisar(await _repository.Anios());

        public async Task<Answer> Empleados() => Revisar(await _repository.Empleados());

        public async Task<Answer> List(int aniId, bool soloMios, string? tipo, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            aniId > 0
                ? Revisar(await _repository.List(aniId, soloMios, Tipos.Contains(tipo ?? "") ? tipo : null, empId, puedeEditar, puedeMiembros, verRestringidos))
                : Vacia();

        public async Task<Answer> Find(int gruId, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            gruId > 0 ? Revisar(await _repository.Find(gruId, empId, puedeEditar, puedeMiembros, verRestringidos)) : Rechazo("No llegó el grupo.");

        public async Task<Answer> Miembros(int gruId, bool historial, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            gruId > 0 ? Revisar(await _repository.Miembros(gruId, historial, empId, puedeEditar, puedeMiembros, verRestringidos)) : Vacia();

        public async Task<Answer> BuscarAlumnos(int gruId, string? texto, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            gruId > 0 && (texto ?? "").Trim().Length >= 2
                ? Revisar(await _repository.BuscarAlumnos(gruId, texto!.Trim(), empId, puedeEditar, puedeMiembros, verRestringidos))
                : Vacia();

        public async Task<Answer> DeAlumno(int aluId, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos) =>
            aluId > 0 ? Revisar(await _repository.DeAlumno(aluId, empId, puedeEditar, puedeMiembros, verRestringidos)) : Vacia();

        public async Task<Answer> Portal(int usuId, int aluId) =>
            usuId > 0 && aluId > 0 ? Revisar(await _repository.Portal(usuId, aluId)) : Vacia();

        public async Task<Answer> Guardar(GrupoGuardarDTO obj)
        {
            if (obj == null) return Rechazo("No llegaron datos.");
            if (string.IsNullOrWhiteSpace(obj.Gru_Nombre)) return Rechazo("Escriba el nombre del grupo.");
            if (obj.Gru_Nombre.Trim().Length > 100) return Rechazo("El nombre admite hasta 100 caracteres.");
            if (!Tipos.Contains(obj.Gru_Tipo ?? "")) return Rechazo("Elija el tipo de grupo.");
            if (obj.Ani_Id <= 0 && !(obj.Gru_Id > 0)) return Rechazo("Elija el año lectivo.");
            if ((obj.Gru_Descripcion ?? "").Trim().Length > 500) return Rechazo("La descripción admite hasta 500 caracteres.");
            if ((obj.Gru_Horario ?? "").Trim().Length > 150) return Rechazo("Los días y la hora admiten hasta 150 caracteres.");
            if ((obj.Gru_Lugar ?? "").Trim().Length > 100) return Rechazo("El lugar admite hasta 100 caracteres.");
            if (obj.Gru_Cupo is <= 0) return Rechazo("El cupo debe ser mayor que cero.");
            if (obj.Gru_ReglaPromedioMin is <= 0 or > 100) return Rechazo("El promedio mínimo debe estar entre 1 y 100.");
            return Escritura(await _repository.Guardar(obj), "No se pudo guardar el grupo.");
        }

        public async Task<Answer> Eliminar(GrupoEliminarDTO obj) =>
            obj == null || obj.Gru_Id <= 0 ? Rechazo("No llegó el grupo.") : Escritura(await _repository.Eliminar(obj), "No se pudo borrar el grupo.");

        public async Task<Answer> Copiar(GrupoCopiarDTO obj) =>
            obj == null || obj.Ani_Origen <= 0 || obj.Ani_Destino <= 0
                ? Rechazo("Elija los dos años.")
                : Escritura(await _repository.Copiar(obj), "No se pudieron copiar los grupos.");

        public async Task<Answer> AgregarMiembro(GrupoMiembroAgregarDTO obj)
        {
            if (obj == null || obj.Gru_Id <= 0) return Rechazo("No llegó el grupo.");
            if (obj.Alu_Id <= 0) return Rechazo("Elija al alumno.");
            if (!Papeles.Contains(obj.Gmi_Papel ?? "miembro")) return Rechazo("Elija el papel del alumno.");
            return Escritura(await _repository.AgregarMiembro(obj), "No se pudo agregar al alumno.");
        }

        public async Task<Answer> CambiarPapel(GrupoMiembroPapelDTO obj)
        {
            if (obj == null || obj.Gmi_Id <= 0) return Rechazo("No llegó el miembro.");
            if (!Papeles.Contains(obj.Gmi_Papel ?? "")) return Rechazo("Elija el papel del alumno.");
            return Escritura(await _repository.CambiarPapel(obj), "No se pudo cambiar el papel.");
        }

        public async Task<Answer> QuitarMiembro(GrupoMiembroQuitarDTO obj)
        {
            if (obj == null || obj.Gmi_Id <= 0) return Rechazo("No llegó el miembro.");
            if ((obj.Motivo ?? "").Trim().Length > 300) return Rechazo("El motivo admite hasta 300 caracteres.");
            return Escritura(await _repository.QuitarMiembro(obj), "No se pudo quitar al alumno.");
        }
    }
}
