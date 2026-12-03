using System;

namespace Gestion.Colegial.Entities.Entities
{
    public partial class CentroAnunciosResult
    {
        public int Anu_Id { get; set; }
        public string Anu_Titulo { get; set; }
        public string Anu_Contenido { get; set; }
        public DateTime Anu_FechaPublicacion { get; set; }
        public DateTime? Anu_FechaExpiracion { get; set; }
        public bool Anu_Activo { get; set; }
        public int EsVigente { get; set; }
        public DateTime Anu_FechaRegistra { get; set; }
        public string PublicadoPor { get; set; }
        public string Anu_Publico { get; set; }
        public int? Anu_NivId { get; set; }
        public int? Anu_CunId { get; set; }
        public int? Anu_SecId { get; set; }
        public string PublicoTexto { get; set; }
        public string Anu_Tipo { get; set; }
        public string TipoNombre { get; set; }
        public bool Anu_EsUrgente { get; set; }
        public bool Silenciado { get; set; }
        public int? Anu_GruId { get; set; }
    }

    public class CentroAnunciosInsertResult
    {
        public int Anu_Id { get; set; }
    }

    public class CentroAnunciosOpcionResult
    {
        public int Id { get; set; }
        public string Texto { get; set; }
    }
}
