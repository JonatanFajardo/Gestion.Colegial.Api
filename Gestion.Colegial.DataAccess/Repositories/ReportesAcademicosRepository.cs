using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>Reportes académicos para Dirección (scripts 113 y 114).</summary>
    public class ReportesAcademicosRepository : RepositoryBase, IReportesAcademicosRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, SqlDbType = SqlDbType.Int, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Fecha(string nombre, DateTime valor) =>
            new SqlParameter() { ParameterName = nombre, SqlDbType = SqlDbType.Date, Value = valor.Date };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, SqlDbType = SqlDbType.VarChar, Size = 10, Value = (object?)valor ?? DBNull.Value };

        public async Task<Answer> DocentesPaseLista(DateTime desde, DateTime hasta, int? nivId, int? cunId, int? seaId, int? empId, string? estado) =>
            await Read<PR_ReporteDocentes_PaseListaResult>("app.PR_ReporteDocentes_PaseLista",
                new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta), Entero("@Niv_Id", nivId), Entero("@Cun_Id", cunId),
                        Entero("@Sea_Id", seaId), Entero("@Emp_Id", empId), Texto("@Estado", estado) });

        public async Task<Answer> DocentesResumen(DateTime desde, DateTime hasta, int? nivId, int? cunId, int? seaId, int? empId) =>
            await Read<PR_ReporteDocentes_ResumenResult>("app.PR_ReporteDocentes_Resumen",
                new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta), Entero("@Niv_Id", nivId), Entero("@Cun_Id", cunId),
                        Entero("@Sea_Id", seaId), Entero("@Emp_Id", empId) });

        public async Task<Answer> Docentes(int anio) =>
            await Read<PR_ReporteDocentes_DocentesResult>("app.PR_ReporteDocentes_Docentes", new[] { Entero("@Anio", anio) });

        public async Task<Answer> Secciones(int aniId) =>
            await Read<PR_Reporte_SeccionesResult>("app.PR_Reporte_Secciones", new[] { Entero("@Ani_Id", aniId) });

        public async Task<Answer> AlumnosSeccion(int seaId) =>
            await Read<PR_Reporte_AlumnosSeccionResult>("app.PR_Reporte_AlumnosSeccion", new[] { Entero("@Sea_Id", seaId) });

        public async Task<Answer> NotasRaras(int anio, int semId, int pacId) =>
            await Read<PR_ReporteNotas_RarasResult>("app.PR_ReporteNotas_Raras",
                new[] { Entero("@Anio", anio), Entero("@Sem_Id", semId), Entero("@Pac_Id", pacId) });

        private static SqlParameter[] Filtros(int anio, int? semId, int? pacId, int? nivId, int? cunId, int? seaId) =>
            new[] { Entero("@Anio", anio), Entero("@Sem_Id", semId), Entero("@Pac_Id", pacId),
                    Entero("@Niv_Id", nivId), Entero("@Cun_Id", cunId), Entero("@Sea_Id", seaId) };

        public async Task<Answer> Ranking(int anio, int? semId, int? pacId, int? nivId, int? cunId, int? seaId) =>
            await Read<PR_Ranking_PromediosResult>("app.PR_Ranking_Promedios", Filtros(anio, semId, pacId, nivId, cunId, seaId));

        public async Task<Answer> Desglose(int anio, int? semId, int? pacId, int? nivId, int? cunId, int? seaId) =>
            await Read<PR_Ranking_DesgloseResult>("app.PR_Ranking_Desglose", Filtros(anio, semId, pacId, nivId, cunId, seaId));

        public async Task<Answer> Progreso(int anio, int semId, int pacId, int seaId, int? aluId) =>
            await Read<PR_Progreso_SeccionResult>("app.PR_Progreso_Seccion",
                new[] { Entero("@Anio", anio), Entero("@Sem_Id", semId), Entero("@Pac_Id", pacId), Entero("@Sea_Id", seaId), Entero("@Alu_Id", aluId) });
    }
}
