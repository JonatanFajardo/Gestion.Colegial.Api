using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>
    /// Elementos fijos del horario (script 100). Las escrituras devuelven una fila { Id, ClasesEnChoque },
    /// por eso usan Search: si el procedimiento lanza un error de validación, queda en Answer (Incidents).
    /// </summary>
    public class HorarioElementosRepository : RepositoryBase, IHorarioElementosRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        public async Task<Answer> List(int aniId) =>
            await Read<PR_tbHorarioElementosResult>("app.PR_tbHorarioElementos_List", new[] { Entero("@Ani_Id", aniId) });

        public async Task<Answer> Find(int helId) =>
            await Search<PR_tbHorarioElementosResult>("app.PR_tbHorarioElementos_Find", new[] { Entero("@Hel_Id", helId) });

        public async Task<Answer> Visor(int anio) =>
            await Read<PR_tbHorarioElementosResult>("app.PR_tbHorarioElementos_Visor", new[] { Entero("@Anio", anio) });

        public async Task<Answer> SeccionesVisor(int anio) =>
            await Read<PR_tbHorarioElementos_SeccionResult>("app.PR_tbHorarioElementos_SeccionesVisor", new[] { Entero("@Anio", anio) });

        public async Task<Answer> Opciones(string nivel, int? aniId, int? nivId, int? cunId, int? mdaId) =>
            await Read<PR_tbHorarioElementos_OpcionResult>("app.PR_tbHorarioElementos_Opciones",
                new[] { Entero("@Ani_Id", aniId), Texto("@Nivel", nivel), Entero("@Niv_Id", nivId), Entero("@Cun_Id", cunId), Entero("@Mda_Id", mdaId) });

        public async Task<Answer> Choque(int cunId, int secId, int? mdaId, int anio, int diaId, int horaInicio, int horaFin) =>
            await Read<PR_tbHorarioElementos_ChoqueResult>("app.PR_tbHorarioElementos_Choque",
                new[] { Entero("@Cun_Id", cunId), Entero("@Sec_Id", secId), Entero("@Mda_Id", mdaId), Entero("@Anio", anio),
                        Entero("@Dia_Id", diaId), Entero("@HoraInicio", horaInicio), Entero("@HoraFin", horaFin) });

        public async Task<Answer> Afectadas(HorarioElementoGuardarDTO obj) =>
            await Read<PR_tbHorarioElementos_AfectadaResult>("app.PR_tbHorarioElementos_Afectadas", new[]
            {
                Entero("@Ani_Id", obj.Ani_Id), Texto("@Hel_Dias", obj.Hel_Dias), Texto("@Hel_HoraInicio", obj.Hel_HoraInicio),
                Texto("@Hel_HoraFin", obj.Hel_HoraFin), Texto("@Hel_Alcance", obj.Hel_Alcance), Entero("@Niv_Id", obj.Niv_Id),
                Entero("@Sea_Id", obj.Sea_Id), Entero("@Mda_Id", obj.Mda_Id)
            });

        public async Task<Answer> Guardar(HorarioElementoGuardarDTO obj) =>
            await Search<PR_tbHorarioElementos_EscrituraResult>("app.PR_tbHorarioElementos_Guardar", new[]
            {
                Entero("@Hel_Id", obj.Hel_Id), Entero("@Ani_Id", obj.Ani_Id), Texto("@Hel_Nombre", obj.Hel_Nombre),
                Texto("@Hel_Tipo", obj.Hel_Tipo), Texto("@Hel_Dias", obj.Hel_Dias), Texto("@Hel_HoraInicio", obj.Hel_HoraInicio),
                Texto("@Hel_HoraFin", obj.Hel_HoraFin), Texto("@Hel_Alcance", obj.Hel_Alcance), Entero("@Niv_Id", obj.Niv_Id),
                Entero("@Sea_Id", obj.Sea_Id), Entero("@Mda_Id", obj.Mda_Id), Texto("@Hel_Color", obj.Hel_Color),
                Texto("@Hel_Icono", obj.Hel_Icono),
                new SqlParameter() { ParameterName = "@Hel_Activo", DbType = DbType.Boolean, Value = obj.Hel_Activo },
                Entero("@Usuario", obj.Usuario),
                new SqlParameter() { ParameterName = "@ConfirmarClases", DbType = DbType.Boolean, Value = obj.ConfirmarClases }
            });

        public async Task<Answer> Eliminar(HorarioElementoEliminarDTO obj) =>
            await Search<PR_tbHorarioElementos_EscrituraResult>("app.PR_tbHorarioElementos_Eliminar",
                new[] { Entero("@Hel_Id", obj.Hel_Id), Entero("@Usuario", obj.Usuario) });
    }
}
