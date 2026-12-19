using Gestion.Colegial.Business.Interfaces;
using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities.DTOs;
using System.Text.Json;

namespace Gestion.Colegial.Business.Services
{
    /// <summary>
    /// Arma los parámetros de cada procedimiento de los scripts 119-121. Las reglas (alcance del docente,
    /// rangos, estados) las valida el procedimiento; aquí solo se pasan.
    /// </summary>
    public class DocenteCalendarioService : IDocenteCalendarioService
    {
        private readonly IDocenteCalendarioRepository _r;

        public DocenteCalendarioService(IDocenteCalendarioRepository r) { _r = r; }

        private static string Lista(IEnumerable<int>? ids) =>
            ids == null ? "" : string.Join(",", ids.Distinct());

        private static string? ListaOnull(IEnumerable<int>? ids)
        {
            string s = Lista(ids);
            return s.Length == 0 ? null : s;
        }

        private Task<string> Lectura(string sp, IDictionary<string, object?> p, string defecto = "{}") => _r.Ejecutar(sp, p, defecto);

        // ───── Tareas ─────
        public Task<string> Grupos(int? empId, int? anio) =>
            Lectura("app.PR_Docente_Grupos", new Dictionary<string, object?> { ["Emp_Id"] = empId, ["Anio"] = anio });

        public Task<string> TareasPanel(int? empId, int? anio, int? horId) =>
            Lectura("app.PR_Tareas_Panel", new Dictionary<string, object?> { ["Emp_Id"] = empId, ["Anio"] = anio, ["Hor_Id"] = horId });

        public Task<string> TareaCrear(TareaCrearDTO o) =>
            Lectura("app.PR_Tareas_Crear", new Dictionary<string, object?>
            {
                ["Hor_Ids"] = Lista(o.Hor_Ids), ["Tar_Titulo"] = o.Tar_Titulo, ["Tar_Descripcion"] = o.Tar_Descripcion,
                ["Tar_FechaEntrega"] = o.Tar_FechaEntrega.Date, ["Tar_Punteo"] = o.Tar_Punteo, ["Usuario"] = o.Usuario, ["Emp_Id"] = o.EmpId
            });

        public Task<string> TareaActualizar(TareaActualizarDTO o) =>
            Lectura("app.PR_Tareas_Editar", new Dictionary<string, object?>
            {
                ["Tar_Id"] = o.Tar_Id, ["Tar_Titulo"] = o.Tar_Titulo, ["Tar_Descripcion"] = o.Tar_Descripcion,
                ["Tar_FechaEntrega"] = o.Tar_FechaEntrega.Date, ["Tar_Punteo"] = o.Tar_Punteo, ["Tar_Estado"] = o.Tar_Estado,
                ["Usuario"] = o.Usuario, ["Emp_Id"] = o.EmpId
            });

        public Task<string> TareaQuitar(TareaQuitarDTO o) =>
            Lectura("app.PR_Tareas_Quitar", new Dictionary<string, object?> { ["Tar_Id"] = o.Tar_Id, ["Usuario"] = o.Usuario, ["Emp_Id"] = o.EmpId });

        public Task<string> TareaPertenece(int tarId, int? empId) =>
            Lectura("app.PR_Tareas_Pertenece", new Dictionary<string, object?> { ["Tar_Id"] = tarId, ["Emp_Id"] = empId });

        public Task<string> Entregas(int tarId, int? empId) =>
            Lectura("app.PR_Tareas_Entregas", new Dictionary<string, object?> { ["Tar_Id"] = tarId, ["Emp_Id"] = empId });

        public Task<string> EntregasGuardar(EntregasGuardarDTO o) =>
            Lectura("app.PR_Tareas_GuardarEntregas", new Dictionary<string, object?>
            {
                ["Tar_Id"] = o.Tar_Id, ["Items"] = JsonSerializer.Serialize(o.Items), ["Usuario"] = o.Usuario, ["Emp_Id"] = o.EmpId
            });

        // ───── Plan de clases ─────
        public Task<string> PlanGrupos(int? empId, int? anio) => Grupos(empId, anio);

        public Task<string> PlanGuardar(PlanGuardarDTO o) =>
            Lectura("app.PR_PlanClases_Guardar", new Dictionary<string, object?>
            {
                ["Pla_Id"] = o.Pla_Id, ["Hor_Id"] = o.Hor_Id, ["Pla_Semana"] = (int)o.Pla_Semana, ["Pla_Tema"] = o.Pla_Tema,
                ["Pla_Objetivos"] = o.Pla_Objetivos, ["Pla_Recursos"] = o.Pla_Recursos, ["Pla_Estado"] = o.Pla_Estado,
                ["Usuario"] = o.Usuario, ["Emp_Id"] = o.EmpId
            });

        public Task<string> PlanQuitar(PlanQuitarDTO o) =>
            Lectura("app.PR_PlanClases_Quitar", new Dictionary<string, object?> { ["Pla_Id"] = o.Pla_Id, ["Usuario"] = o.Usuario, ["Emp_Id"] = o.EmpId });

        public Task<string> PlanGrupo(int horId, int? empId) =>
            Lectura("app.PR_PlanClases_Grupo", new Dictionary<string, object?> { ["Hor_Id"] = horId, ["Emp_Id"] = empId });

        public Task<string> PlanDestinos(int horId, int? empId) =>
            Lectura("app.PR_PlanClases_Destinos", new Dictionary<string, object?> { ["Hor_Id"] = horId, ["Emp_Id"] = empId }, "[]");

        public Task<string> PlanCopiar(PlanCopiarDTO o) =>
            Lectura("app.PR_PlanClases_Copiar", new Dictionary<string, object?>
            {
                ["Hor_Id"] = o.Hor_Id, ["Destinos"] = Lista(o.Destinos), ["Semanas"] = ListaOnull(o.Semanas),
                ["Reemplazar"] = o.Reemplazar, ["Confirmar"] = o.Confirmar, ["Usuario"] = o.Usuario, ["Emp_Id"] = o.EmpId
            });

        // ───── Calendario ─────
        public Task<string> SerieGuardar(EventoSerieGuardarDTO o) =>
            Lectura("app.PR_tbEventosCalendario_GuardarSerie", new Dictionary<string, object?>
            {
                ["Eve_Titulo"] = o.Eve_Titulo, ["Eve_Descripcion"] = o.Eve_Descripcion, ["Eve_Tipo"] = o.Eve_Tipo, ["Eve_Lugar"] = o.Eve_Lugar,
                ["Eve_TodoElDia"] = o.Eve_TodoElDia, ["Eve_Inicio"] = o.Eve_Inicio, ["Eve_Fin"] = o.Eve_Fin,
                ["Secciones"] = ListaOnull(o.Secciones), ["Roles"] = ListaOnull(o.Roles), ["Empleados"] = ListaOnull(o.Empleados),
                ["Alumnos"] = ListaOnull(o.Alumnos), ["Repite"] = o.Repite, ["RepiteHasta"] = o.RepiteHasta?.Date,
                ["Publicar"] = o.Publicar, ["Usuario"] = o.Usuario
            });

        public Task<string> SerieInfo(int eveId) =>
            Lectura("app.PR_tbEventosCalendario_SerieInfo", new Dictionary<string, object?> { ["Eve_Id"] = eveId });

        public Task<string> SeriePublicar(EventoSerieAccionDTO o) =>
            Lectura("app.PR_tbEventosCalendario_PublicarSerie", new Dictionary<string, object?>
                { ["Eve_Id"] = o.Eve_Id, ["Publicar"] = o.Publicar, ["DesdeEste"] = o.DesdeEste, ["Usuario"] = o.Usuario });

        public Task<string> SerieEliminar(EventoSerieAccionDTO o) =>
            Lectura("app.PR_tbEventosCalendario_EliminarSerie", new Dictionary<string, object?>
                { ["Eve_Id"] = o.Eve_Id, ["DesdeEste"] = o.DesdeEste, ["Usuario"] = o.Usuario });

        // ───── Sustituciones ─────
        public Task<string> SustitucionesReporte(DateTime desde, DateTime hasta, int? empId) =>
            Lectura("app.PR_Sustituciones_ReporteDocentes", new Dictionary<string, object?> { ["Desde"] = desde.Date, ["Hasta"] = hasta.Date, ["Emp_Id"] = empId });

        public Task<string> SustitucionesHorasPorDocente(DateTime desde, DateTime hasta, int? empId) =>
            Lectura("app.PR_Sustituciones_HorasPorDocente", new Dictionary<string, object?> { ["Desde"] = desde.Date, ["Hasta"] = hasta.Date, ["Emp_Id"] = empId }, "[]");
    }
}
