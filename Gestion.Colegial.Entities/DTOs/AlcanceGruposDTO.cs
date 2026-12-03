namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>
    /// Alcance de quien publica un anuncio sobre los grupos y actividades (script 097): su empleado y los
    /// permisos que decide el servidor con el usuario firmado. Con él se filtra la lista de grupos y se
    /// valida el grupo elegido (los restringidos solo los ve su responsable o quien puede verlos).
    /// </summary>
    public class AlcanceGrupos
    {
        public int? EmpId { get; set; }
        public bool PuedeEditar { get; set; }
        public bool PuedeMiembros { get; set; }
        public bool VerRestringidos { get; set; }
    }
}
