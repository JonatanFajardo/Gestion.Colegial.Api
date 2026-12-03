namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>Base de las escrituras de encuestas: el usuario lo pone el servidor.</summary>
    public class EncuestaEscritorDTO
    {
        public int? Usuario { get; set; }
    }

    public class EncuestaPreguntaDTO
    {
        public string? Texto { get; set; }
        public bool Multiple { get; set; }
        public List<string>? Opciones { get; set; }
    }

    public class EncuestaGuardarDTO : EncuestaEscritorDTO
    {
        public int? Enq_Id { get; set; }
        public string? Titulo { get; set; }
        public string? Descripcion { get; set; }
        public string? Tipo { get; set; }
        public int? NivId { get; set; }
        public int? CunId { get; set; }
        public int? SecId { get; set; }
        public DateTime? FechaInicio { get; set; }
        public DateTime? FechaCierre { get; set; }
        public bool PorHijo { get; set; }
        public bool MostrarResultados { get; set; }
        public List<EncuestaPreguntaDTO>? Preguntas { get; set; }
    }

    public class EncuestaIdDTO : EncuestaEscritorDTO
    {
        public int Id { get; set; }
    }

    public class EncuestaRespuestaItemDTO
    {
        public int Pregunta { get; set; }
        public int Opcion { get; set; }
    }

    /// <summary>Respuesta de una familia (Alu_Id solo cuando la encuesta es "por hijo").</summary>
    public class EncuestaResponderDTO : EncuestaEscritorDTO
    {
        public int Enq_Id { get; set; }
        public int? Alu_Id { get; set; }
        public List<EncuestaRespuestaItemDTO>? Respuestas { get; set; }
    }
}
