namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>Crear o editar una plantilla de carta (script 103). Cpl_Id vacío = plantilla nueva.</summary>
    public class CartaPlantillaDTO
    {
        public int? Cpl_Id { get; set; }
        public string? Cpl_Nombre { get; set; }
        public string? Cpl_Asunto { get; set; }
        public string? Cpl_Cuerpo { get; set; }
        /// <summary>Lo pone la API con el usuario firmado.</summary>
        public int? Usuario { get; set; }
    }

    public class CartaEliminarDTO
    {
        public int Cpl_Id { get; set; }
        public int? Usuario { get; set; }
    }

    /// <summary>Una carta ya armada para un alumno.</summary>
    public class CartaItemDTO
    {
        public int Alu_Id { get; set; }
        public string? Asunto { get; set; }
        public string? Cuerpo { get; set; }
    }

    /// <summary>Guarda en el registro las cartas de un lote. PuedeVerSaldo lo confirma la API según el usuario.</summary>
    public class CartasRegistrarDTO
    {
        public Guid Cae_Lote { get; set; }
        public int Cpl_Id { get; set; }
        public List<CartaItemDTO>? Cartas { get; set; }
        public int? Usuario { get; set; }
        public bool PuedeVerSaldo { get; set; }
    }
}
