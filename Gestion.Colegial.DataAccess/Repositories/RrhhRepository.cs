using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>
    /// Acceso genérico para el módulo de RRHH: ejecuta un procedimiento y devuelve todos sus resultados
    /// como listas de filas (nombre de columna -> valor). Lo usan datos laborales, calendario de
    /// ausencias, resumen de asistencia, avisos de vacaciones e importador.
    /// </summary>
    public class RrhhRepository
    {
        public async Task<List<List<Dictionary<string, object?>>>> Ejecutar(string procedimiento, params (string Nombre, object? Valor)[] parametros)
        {
            var resultado = new List<List<Dictionary<string, object?>>>();
            using var cn = new SqlConnection(Connection.GetConnectionString());
            using var cmd = new SqlCommand(procedimiento, cn) { CommandType = CommandType.StoredProcedure, CommandTimeout = 120 };
            foreach (var (nombre, valor) in parametros)
                cmd.Parameters.AddWithValue(nombre, valor ?? DBNull.Value);
            await cn.OpenAsync();
            using var rd = await cmd.ExecuteReaderAsync();
            do
            {
                var filas = new List<Dictionary<string, object?>>();
                while (await rd.ReadAsync())
                {
                    var fila = new Dictionary<string, object?>(rd.FieldCount);
                    for (int i = 0; i < rd.FieldCount; i++)
                    {
                        object v = rd.GetValue(i);
                        if (v is DBNull) fila[rd.GetName(i)] = null;
                        else if (v is DateTime d) fila[rd.GetName(i)] = d.TimeOfDay == TimeSpan.Zero ? d.ToString("yyyy-MM-dd") : d.ToString("yyyy-MM-ddTHH:mm:ss");
                        else fila[rd.GetName(i)] = v;
                    }
                    filas.Add(fila);
                }
                resultado.Add(filas);
            } while (await rd.NextResultAsync());
            return resultado;
        }
    }
}
