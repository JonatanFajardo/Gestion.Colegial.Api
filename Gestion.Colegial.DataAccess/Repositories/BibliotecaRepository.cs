using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>
    /// Biblioteca (script 098). Las escrituras devuelven una fila (PR_Biblioteca_EscrituraResult), por eso
    /// usan Search: si el procedimiento lanza un error, Search lo deja en Answer y no lo relanza.
    /// </summary>
    public class BibliotecaRepository : RepositoryBase, IBibliotecaRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Decimal_(string nombre, decimal? valor) =>
            new SqlParameter() { ParameterName = nombre, SqlDbType = SqlDbType.Decimal, Precision = 10, Scale = 2, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Fecha(string nombre, DateTime valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Date, Value = valor.Date };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        private static readonly SqlParameter[] Ninguno = Array.Empty<SqlParameter>();

        private Task<Answer> Escribir(string procedimiento, params SqlParameter[] parametros) =>
            Search<PR_Biblioteca_EscrituraResult>(procedimiento, parametros);

        // ───────────── Lecturas ─────────────
        public async Task<Answer> Reglas() => await Search<PR_Biblioteca_ReglasResult>("app.PR_Biblioteca_Reglas", Ninguno);
        public async Task<Answer> Resumen() => await Search<PR_Biblioteca_ResumenResult>("app.PR_Biblioteca_Resumen", Ninguno);
        public async Task<Answer> Titulos() => await Read<PR_Biblioteca_TitulosResult>("app.PR_Biblioteca_Titulos", Ninguno);

        public async Task<Answer> Ejemplares(int? btiId) =>
            await Read<PR_Biblioteca_EjemplaresResult>("app.PR_Biblioteca_Ejemplares", new[] { Entero("@Bti_Id", btiId) });

        public async Task<Answer> EjemplarPorCodigo(string codigo) =>
            await Search<PR_Biblioteca_EjemplarPorCodigoResult>("app.PR_Biblioteca_EjemplarPorCodigo", new[] { Texto("@Codigo", codigo) });

        public async Task<Answer> Lectores(string buscar) =>
            await Read<PR_Biblioteca_LectoresResult>("app.PR_Biblioteca_Lectores", new[] { Texto("@Buscar", buscar) });

        public async Task<Answer> Prestamos(string estado, int dias) =>
            await Read<PR_Biblioteca_PrestamosResult>("app.PR_Biblioteca_Prestamos", new[] { Texto("@Estado", estado), Entero("@Dias", dias) });

        public async Task<Answer> Multas(string? estado) =>
            await Read<PR_Biblioteca_MultasResult>("app.PR_Biblioteca_Multas", new[] { Texto("@Estado", estado) });

        public async Task<Answer> Reservas() => await Read<PR_Biblioteca_ReservasResult>("app.PR_Biblioteca_Reservas", Ninguno);
        public async Task<Answer> Materias() => await Read<PR_Biblioteca_MateriaResult>("app.PR_Biblioteca_Materias", Ninguno);
        public async Task<Answer> Niveles() => await Read<PR_Biblioteca_NivelResult>("app.PR_Biblioteca_Niveles", Ninguno);

        public async Task<Answer> Grados(int nivId) =>
            await Read<PR_Biblioteca_GradoResult>("app.PR_Biblioteca_Grados", new[] { Entero("@Niv_Id", nivId) });

        public async Task<Answer> Secciones(int cunId) =>
            await Read<PR_Biblioteca_SeccionResult>("app.PR_Biblioteca_Secciones", new[] { Entero("@Cun_Id", cunId) });

        public async Task<Answer> SeccionPrevia(int seaId, int btiId) =>
            await Search<PR_Biblioteca_SeccionPreviaResult>("app.PR_Biblioteca_SeccionPrevia", new[] { Entero("@Sea_Id", seaId), Entero("@Bti_Id", btiId) });

        public async Task<Answer> Alumno(int aluId) =>
            await Read<PR_Biblioteca_AlumnoResult>("app.PR_Biblioteca_Alumno", new[] { Entero("@Alu_Id", aluId) });

        public async Task<Answer> Portal(int usuId, int aluId) =>
            await Read<PR_Biblioteca_AlumnoResult>("app.PR_Biblioteca_Portal", new[] { Entero("@Usu_Id", usuId), Entero("@Alu_Id", aluId) });

        public async Task<Answer> ReporteAtrasados() =>
            await Read<PR_Biblioteca_ReporteAtrasadosResult>("app.PR_Biblioteca_ReporteAtrasados", Ninguno);

        public async Task<Answer> ReporteMasPrestados(DateTime desde, DateTime hasta) =>
            await Read<PR_Biblioteca_ReporteMasPrestadosResult>("app.PR_Biblioteca_ReporteMasPrestados", new[] { Fecha("@Desde", desde), Fecha("@Hasta", hasta) });

        // ───────────── Escrituras ─────────────
        public Task<Answer> TituloGuardar(BibliotecaTituloDTO obj) => Escribir("app.PR_Biblioteca_TituloGuardar",
            Entero("@Bti_Id", obj.Bti_Id is > 0 ? obj.Bti_Id : null), Texto("@Titulo", obj.Titulo), Texto("@Autores", obj.Autores),
            Texto("@Isbn", obj.Isbn), Texto("@Editorial", obj.Editorial), Entero("@AnioPublicacion", obj.AnioPublicacion),
            Entero("@Mat_Id", obj.Mat_Id), Texto("@Categoria", obj.Categoria), Texto("@Tipo", obj.Tipo), Texto("@Resumen", obj.Resumen),
            Entero("@Usuario", obj.Usuario));

        public Task<Answer> TituloEliminar(BibliotecaIdDTO obj) =>
            Escribir("app.PR_Biblioteca_TituloEliminar", Entero("@Bti_Id", obj.Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> EjemplaresAgregar(BibliotecaEjemplaresDTO obj) => Escribir("app.PR_Biblioteca_EjemplaresAgregar",
            Entero("@Bti_Id", obj.Bti_Id), Texto("@Codigo", obj.Codigo), Entero("@Cantidad", obj.Cantidad),
            Texto("@Ubicacion", obj.Ubicacion), Entero("@Usuario", obj.Usuario));

        public Task<Answer> EjemplarEditar(BibliotecaEjemplarDTO obj) => Escribir("app.PR_Biblioteca_EjemplarEditar",
            Entero("@Bej_Id", obj.Bej_Id), Texto("@Codigo", obj.Codigo), Texto("@Estado", obj.Estado),
            Texto("@Ubicacion", obj.Ubicacion), Texto("@Nota", obj.Nota), Entero("@Usuario", obj.Usuario));

        public Task<Answer> Prestar(BibliotecaLectorDTO obj) => Escribir("app.PR_Biblioteca_Prestar",
            Entero("@Bej_Id", obj.Bej_Id), Entero("@Alu_Id", obj.Alu_Id), Entero("@Emp_Id", obj.Emp_Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> Devolver(BibliotecaDevolverDTO obj) => Escribir("app.PR_Biblioteca_Devolver",
            Entero("@Bpr_Id", obj.Bpr_Id), Texto("@EstadoEjemplar", obj.EstadoEjemplar), Entero("@Usuario", obj.Usuario));

        public Task<Answer> Renovar(BibliotecaIdDTO obj) =>
            Escribir("app.PR_Biblioteca_Renovar", Entero("@Bpr_Id", obj.Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> PrestarSeccion(BibliotecaSeccionDTO obj) => Escribir("app.PR_Biblioteca_PrestarSeccion",
            Entero("@Sea_Id", obj.Sea_Id), Entero("@Bti_Id", obj.Bti_Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> Reservar(BibliotecaLectorDTO obj) => Escribir("app.PR_Biblioteca_Reservar",
            Entero("@Bti_Id", obj.Bti_Id), Entero("@Alu_Id", obj.Alu_Id), Entero("@Emp_Id", obj.Emp_Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> ReservaCancelar(BibliotecaIdDTO obj) =>
            Escribir("app.PR_Biblioteca_ReservaCancelar", Entero("@Bre_Id", obj.Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> MultaCargar(BibliotecaIdDTO obj) =>
            Escribir("app.PR_Biblioteca_MultaCargar", Entero("@Bpr_Id", obj.Id), Entero("@Usuario", obj.Usuario));

        public Task<Answer> MultaCondonar(BibliotecaCondonarDTO obj) => Escribir("app.PR_Biblioteca_MultaCondonar",
            Entero("@Bpr_Id", obj.Bpr_Id), Texto("@Motivo", obj.Motivo), Entero("@Usuario", obj.Usuario));

        public Task<Answer> ReglasGuardar(BibliotecaReglasDTO obj) => Escribir("app.PR_Biblioteca_ReglasGuardar",
            Entero("@DiasAlumno", obj.DiasAlumno), Entero("@DiasEmpleado", obj.DiasEmpleado),
            Entero("@RenovacionesAlumno", obj.RenovacionesAlumno), Entero("@RenovacionesEmpleado", obj.RenovacionesEmpleado),
            Entero("@MaxAlumno", obj.MaxAlumno), Entero("@MaxEmpleado", obj.MaxEmpleado), Entero("@DiasApartado", obj.DiasApartado),
            Decimal_("@MultaDia", obj.MultaDia), Decimal_("@TopeMulta", obj.TopeMulta), Entero("@Usuario", obj.Usuario));
    }
}
