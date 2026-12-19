using Gestion.Colegial.DataAccess.Interfaces;
using Serilog;
using System.Data;
using System.Data.SqlClient;
using System.Text;
using System.Text.Json;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>Ejecuta procedimientos que responden JSON y lo entrega tal cual (scripts 119-121).</summary>
    public class DocenteCalendarioRepository : IDocenteCalendarioRepository
    {
        private static SqlParameter Parametro(string nombre, object? valor)
        {
            var p = new SqlParameter { ParameterName = nombre.StartsWith("@") ? nombre : "@" + nombre };
            switch (valor)
            {
                case null: p.Value = DBNull.Value; break;
                case DateTime d: p.DbType = DbType.DateTime2; p.Value = d; break;
                case bool b: p.DbType = DbType.Boolean; p.Value = b; break;
                case decimal m: p.SqlDbType = SqlDbType.Decimal; p.Precision = 9; p.Scale = 2; p.Value = m; break;
                case string s: p.DbType = DbType.String; p.Value = string.IsNullOrWhiteSpace(s) ? DBNull.Value : s.Trim(); break;
                default: p.Value = valor; break;
            }
            return p;
        }

        public async Task<string> Ejecutar(string procedimiento, IDictionary<string, object?> parametros, string defecto)
        {
            try
            {
                using var conexion = new SqlConnection(Connection.GetConnectionString());
                using var comando = new SqlCommand(procedimiento, conexion) { CommandType = CommandType.StoredProcedure };
                foreach (var par in parametros) comando.Parameters.Add(Parametro(par.Key, par.Value));
                await conexion.OpenAsync();
                using var lector = await comando.ExecuteReaderAsync();
                // FOR JSON entrega el texto en pedazos de ~2 KB (una fila cada uno): se unen todos.
                var texto = new StringBuilder();
                while (await lector.ReadAsync())
                    if (!lector.IsDBNull(0)) texto.Append(lector.GetString(0));
                string json = texto.ToString();
                return string.IsNullOrWhiteSpace(json) ? defecto : json;
            }
            catch (SqlException ex) when (ex.Number >= 50000 && ex.Number < 51000)
            {
                return JsonSerializer.Serialize(new { Ok = false, Mensaje = ex.Message });
            }
            catch (Exception ex)
            {
                Log.Error(ex, "Error al ejecutar {Procedimiento}", procedimiento);
                return JsonSerializer.Serialize(new { Ok = false, Error = true, Mensaje = "No se pudo completar la acción. Intente de nuevo." });
            }
        }
    }
}
