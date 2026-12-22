namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>
    /// Procedimientos del paquete docente-calendario (scripts 119-121) que responden JSON
    /// (FOR JSON): tareas y entregas, plan de clases, series del calendario y reportes de sustituciones.
    /// </summary>
    public interface IDocenteCalendarioRepository
    {
        /// <summary>
        /// Ejecuta el procedimiento y devuelve el JSON que responde. Un error de validación
        /// (THROW 50000+) vuelve como {"Ok":false,"Mensaje":"..."}; cualquier otro, con un mensaje general.
        /// En lecturas fallidas devuelve <paramref name="defecto"/> si no se pide el mensaje.
        /// </summary>
        Task<string> Ejecutar(string procedimiento, IDictionary<string, object?> parametros, string defecto);
    }
}
