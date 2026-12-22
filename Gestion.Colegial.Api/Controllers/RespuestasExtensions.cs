using Gestion.Colegial.Entities;

namespace Gestion.Colegial.Api.Controllers
{
    internal static class RespuestasExtensions
    {
        /// <summary>Lista de un Answer, o lista vacía si hubo error (el detalle ya quedó en el registro de la API).</summary>
        public static object Lista(this Answer a) => a.Access || a.Data is string ? Array.Empty<object>() : a.Data;
    }
}
