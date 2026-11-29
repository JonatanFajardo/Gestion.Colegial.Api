using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>
    /// Grupos y actividades (script 097). Las escrituras devuelven una fila { Id, Estado }, por eso usan
    /// Search: si el procedimiento lanza un error, queda en Answer (Incidents) y no se relanza.
    /// </summary>
    public class GruposActividadesRepository : RepositoryBase, IGruposActividadesRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Booleano(string nombre, bool valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Boolean, Value = valor };

        private static SqlParameter Fecha(string nombre, DateTime? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Date, Value = valor.HasValue ? valor.Value.Date : DBNull.Value };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        private static SqlParameter Decimal(string nombre, decimal? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Decimal, Value = (object?)valor ?? DBNull.Value };

        private static IEnumerable<SqlParameter> Alcance(int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos)
        {
            yield return Entero("@EmpId", empId);
            yield return Booleano("@PuedeEditar", puedeEditar);
            yield return Booleano("@PuedeMiembros", puedeMiembros);
            yield return Booleano("@VerRestringidos", verRestringidos);
        }

        private static IEnumerable<SqlParameter> Escritor(GrupoEscritorDTO obj)
        {
            yield return Entero("@UsuId", obj.UsuId);
            foreach (var p in Alcance(obj.EmpId, obj.PuedeEditar, obj.PuedeMiembros, obj.VerRestringidos)) yield return p;
        }

        public async Task<Answer> Anios() => await Read<PR_Grupos_AniosResult>("app.PR_Grupos_Anios", new SqlParameter[0]);

        public async Task<Answer> Empleados() => await Read<PR_Grupos_EmpleadosResult>("app.PR_Grupos_Empleados", new SqlParameter[0]);

        public async Task<Answer> List(int aniId, bool soloMios, string? tipo, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos)
        {
            var p = new List<SqlParameter> { Entero("@Ani_Id", aniId), Booleano("@SoloMios", soloMios), Texto("@Tipo", tipo) };
            p.AddRange(Alcance(empId, puedeEditar, puedeMiembros, verRestringidos));
            return await Read<PR_Grupos_ListResult>("app.PR_Grupos_List", p.ToArray());
        }

        public async Task<Answer> Find(int gruId, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos)
        {
            var p = new List<SqlParameter> { Entero("@Gru_Id", gruId) };
            p.AddRange(Alcance(empId, puedeEditar, puedeMiembros, verRestringidos));
            return await Search<PR_Grupos_FindResult>("app.PR_Grupos_Find", p.ToArray());
        }

        public async Task<Answer> Miembros(int gruId, bool historial, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos)
        {
            var p = new List<SqlParameter> { Entero("@Gru_Id", gruId), Booleano("@Historial", historial) };
            p.AddRange(Alcance(empId, puedeEditar, puedeMiembros, verRestringidos));
            return await Read<PR_Grupos_MiembrosResult>("app.PR_Grupos_Miembros", p.ToArray());
        }

        public async Task<Answer> BuscarAlumnos(int gruId, string texto, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos)
        {
            var p = new List<SqlParameter> { Entero("@Gru_Id", gruId), Texto("@Texto", texto) };
            p.AddRange(Alcance(empId, puedeEditar, puedeMiembros, verRestringidos));
            return await Read<PR_Grupos_BuscarAlumnosResult>("app.PR_Grupos_BuscarAlumnos", p.ToArray());
        }

        public async Task<Answer> DeAlumno(int aluId, int? empId, bool puedeEditar, bool puedeMiembros, bool verRestringidos)
        {
            var p = new List<SqlParameter> { Entero("@Alu_Id", aluId) };
            p.AddRange(Alcance(empId, puedeEditar, puedeMiembros, verRestringidos));
            return await Read<PR_Grupos_DeAlumnoResult>("app.PR_Grupos_DeAlumno", p.ToArray());
        }

        public async Task<Answer> Portal(int usuId, int aluId) =>
            await Read<PR_Grupos_PortalResult>("app.PR_Grupos_Portal", new[] { Entero("@Usu_Id", usuId), Entero("@Alu_Id", aluId) });

        public async Task<Answer> Guardar(GrupoGuardarDTO obj)
        {
            var p = new List<SqlParameter>
            {
                Entero("@Gru_Id", obj.Gru_Id), Entero("@Ani_Id", obj.Ani_Id), Texto("@Gru_Tipo", obj.Gru_Tipo), Texto("@Gru_Nombre", obj.Gru_Nombre),
                Texto("@Gru_Descripcion", obj.Gru_Descripcion), Entero("@Emp_Id", obj.Emp_Id), Texto("@Gru_Horario", obj.Gru_Horario),
                Texto("@Gru_Lugar", obj.Gru_Lugar), Entero("@Gru_Cupo", obj.Gru_Cupo), Booleano("@Gru_Restringido", obj.Gru_Restringido),
                Booleano("@Gru_EsActivo", obj.Gru_EsActivo), Booleano("@Gru_ReglaReprobadas", obj.Gru_ReglaReprobadas),
                Decimal("@Gru_ReglaPromedioMin", obj.Gru_ReglaPromedioMin), Booleano("@Gru_ReglaDisciplina", obj.Gru_ReglaDisciplina),
                Entero("@UsuId", obj.UsuId), Booleano("@PuedeEditar", obj.PuedeEditar)
            };
            return await Search<PR_Grupos_EscrituraResult>("app.PR_Grupos_Guardar", p.ToArray());
        }

        public async Task<Answer> Eliminar(GrupoEliminarDTO obj) =>
            await Search<PR_Grupos_EscrituraResult>("app.PR_Grupos_Eliminar",
                new[] { Entero("@Gru_Id", obj.Gru_Id), Entero("@UsuId", obj.UsuId), Booleano("@PuedeEditar", obj.PuedeEditar) });

        public async Task<Answer> Copiar(GrupoCopiarDTO obj) =>
            await Search<PR_Grupos_EscrituraResult>("app.PR_Grupos_Copiar",
                new[] { Entero("@Ani_Origen", obj.Ani_Origen), Entero("@Ani_Destino", obj.Ani_Destino), Entero("@UsuId", obj.UsuId), Booleano("@PuedeEditar", obj.PuedeEditar) });

        public async Task<Answer> AgregarMiembro(GrupoMiembroAgregarDTO obj)
        {
            var p = new List<SqlParameter>
            {
                Entero("@Gru_Id", obj.Gru_Id), Entero("@Alu_Id", obj.Alu_Id), Texto("@Gmi_Papel", obj.Gmi_Papel), Fecha("@Gmi_FechaAlta", obj.Gmi_FechaAlta)
            };
            p.AddRange(Escritor(obj));
            return await Search<PR_Grupos_EscrituraResult>("app.PR_Grupos_AgregarMiembro", p.ToArray());
        }

        public async Task<Answer> CambiarPapel(GrupoMiembroPapelDTO obj)
        {
            var p = new List<SqlParameter> { Entero("@Gmi_Id", obj.Gmi_Id), Texto("@Gmi_Papel", obj.Gmi_Papel) };
            p.AddRange(Escritor(obj));
            return await Search<PR_Grupos_EscrituraResult>("app.PR_Grupos_CambiarPapel", p.ToArray());
        }

        public async Task<Answer> QuitarMiembro(GrupoMiembroQuitarDTO obj)
        {
            var p = new List<SqlParameter> { Entero("@Gmi_Id", obj.Gmi_Id), Fecha("@Gmi_FechaBaja", obj.Gmi_FechaBaja), Texto("@Motivo", obj.Motivo) };
            p.AddRange(Escritor(obj));
            return await Search<PR_Grupos_EscrituraResult>("app.PR_Grupos_QuitarMiembro", p.ToArray());
        }
    }
}
