namespace Gestion.Colegial.Entities.DTOs.finansas
{
    public class GenerarMensualidadRequestDto
    {
        public byte Mes { get; set; }
        public short Anio { get; set; }
        public int UsuarioId { get; set; }
        public int? ConceptoMensualidadId { get; set; }
        /// <summary>Opcional: fecha de vencimiento de los cargos (sin ella, 10 días después de hoy).</summary>
        public DateTime? FechaVencimiento { get; set; }
        /// <summary>Opcional: comentario que se agrega al texto de cada cargo.</summary>
        public string? Comentario { get; set; }
    }
}
