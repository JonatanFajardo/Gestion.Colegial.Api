using System.Data;
using System.Data.SqlClient;
using Serilog;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>Respuesta de un procedimiento: filas como diccionarios (columna → valor) o un error legible.</summary>
    public record ResultadoTabla(bool Ok, string? Error, List<Dictionary<string, object?>> Filas)
    {
        public Dictionary<string, object?>? Primera => Filas.Count > 0 ? Filas[0] : null;
    }

    /// <summary>
    /// Acceso genérico para las pantallas de Estudiantes (scripts 125 a 128): ejecuta un procedimiento y
    /// devuelve sus filas tal cual. Los errores de validación del procedimiento (THROW, severidad 16)
    /// llegan como texto para mostrárselo a la persona; los demás errores quedan en el log.
    /// </summary>
    public interface IEstudiantesRepository
    {
        Task<ResultadoTabla> Ejecutar(string procedimiento, params SqlParameter[] parametros);
    }

    public class EstudiantesRepository : IEstudiantesRepository
    {
        public async Task<ResultadoTabla> Ejecutar(string procedimiento, params SqlParameter[] parametros)
        {
            try
            {
                using var conexion = new SqlConnection(Connection.GetConnectionString());
                using var comando = new SqlCommand(procedimiento, conexion) { CommandType = CommandType.StoredProcedure };
                comando.Parameters.AddRange(parametros);
                await conexion.OpenAsync();
                using var lector = await comando.ExecuteReaderAsync();

                var filas = new List<Dictionary<string, object?>>();
                while (await lector.ReadAsync())
                {
                    var fila = new Dictionary<string, object?>(lector.FieldCount);
                    for (int i = 0; i < lector.FieldCount; i++)
                        fila[lector.GetName(i)] = await lector.IsDBNullAsync(i) ? null : lector.GetValue(i);
                    filas.Add(fila);
                }
                return new ResultadoTabla(true, null, filas);
            }
            catch (SqlException ex) when (ex.Class == 16 && ex.Number >= 50000)
            {
                // Validación del procedimiento: el texto ya está escrito para la persona.
                return new ResultadoTabla(false, ex.Message, new());
            }
            catch (Exception ex)
            {
                Log.Error(ex, "Error al ejecutar {Procedimiento}", procedimiento);
                return new ResultadoTabla(false, "No se pudo completar la operación. Intente de nuevo.", new());
            }
        }

        // ── Parámetros ──
        public static SqlParameter Entero(string nombre, int? valor) =>
            new(nombre, SqlDbType.Int) { Value = (object?)valor ?? DBNull.Value };

        public static SqlParameter Booleano(string nombre, bool valor) =>
            new(nombre, SqlDbType.Bit) { Value = valor };

        public static SqlParameter Fecha(string nombre, DateTime? valor) =>
            new(nombre, SqlDbType.Date) { Value = valor.HasValue ? valor.Value.Date : DBNull.Value };

        public static SqlParameter FechaHora(string nombre, DateTime? valor) =>
            new(nombre, SqlDbType.DateTime2) { Value = (object?)valor ?? DBNull.Value };

        public static SqlParameter Texto(string nombre, string? valor) =>
            new(nombre, SqlDbType.NVarChar, -1) { Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        public static SqlParameter Ascii(string nombre, string? valor) =>
            new(nombre, SqlDbType.VarChar, -1) { Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };
    }
}
