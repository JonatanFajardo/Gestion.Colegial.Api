namespace Gestion.Colegial.Entities.Entities
{
    /// <summary>Encuestas para las familias (script 104).</summary>
    public class PR_Encuestas_ListResult
    {
        public int Enq_Id { get; set; }
        public string? Enq_Titulo { get; set; }
        public string? Enq_Tipo { get; set; }
        public string? TipoNombre { get; set; }
        public DateTime Enq_FechaInicio { get; set; }
        public DateTime Enq_FechaCierre { get; set; }
        public bool Enq_PorHijo { get; set; }
        public bool Enq_MostrarResultados { get; set; }
        public string? Estado { get; set; }
        public string? PublicoTexto { get; set; }
        public int Preguntas { get; set; }
        public int Respuestas { get; set; }
        public int Alumnos { get; set; }
        public int AlumnosRespondidos { get; set; }
    }

    public class PR_Encuestas_FindResult
    {
        public int Enq_Id { get; set; }
        public string? Enq_Titulo { get; set; }
        public string? Enq_Descripcion { get; set; }
        public string? Enq_Tipo { get; set; }
        public string? TipoNombre { get; set; }
        public int? Enq_NivId { get; set; }
        public int? Enq_CunId { get; set; }
        public int? Enq_SecId { get; set; }
        public DateTime Enq_FechaInicio { get; set; }
        public DateTime Enq_FechaCierre { get; set; }
        public bool Enq_PorHijo { get; set; }
        public bool Enq_MostrarResultados { get; set; }
        public bool Enq_CerradaManual { get; set; }
        public string? Estado { get; set; }
        public string? PublicoTexto { get; set; }
        public int Respuestas { get; set; }
    }

    /// <summary>Una fila por opción, con los datos de su pregunta.</summary>
    public class PR_Encuestas_PreguntasResult
    {
        public int Eqp_Id { get; set; }
        public string? Eqp_Texto { get; set; }
        public bool Eqp_Multiple { get; set; }
        public int Eqp_Orden { get; set; }
        public int Eqo_Id { get; set; }
        public string? Eqo_Texto { get; set; }
        public int Eqo_Orden { get; set; }
    }

    public class PR_Encuestas_ResultadosResult : PR_Encuestas_PreguntasResult
    {
        public int Votos { get; set; }
        public int Respondieron { get; set; }
    }

    public class PR_Encuestas_SeguimientoResult
    {
        public int Alu_Id { get; set; }
        public string? Alumno { get; set; }
        public string? Nivel { get; set; }
        public string? Grado { get; set; }
        public string? Seccion { get; set; }
        public string? Encargados { get; set; }
        public bool TienePortal { get; set; }
        public bool Respondio { get; set; }
        public DateTime? FechaRespuesta { get; set; }
    }

    public class PR_Encuestas_OpcionResult
    {
        public int? Id { get; set; }
        public string? Codigo { get; set; }
        public string? Texto { get; set; }
    }

    public class PR_Encuestas_EscrituraResult
    {
        public int Id { get; set; }
        public string? Estado { get; set; }
    }

    public class PR_Portal_EncuestasResult
    {
        public int Enq_Id { get; set; }
        public string? Enq_Titulo { get; set; }
        public string? Enq_Descripcion { get; set; }
        public string? Enq_Tipo { get; set; }
        public string? TipoNombre { get; set; }
        public DateTime Enq_FechaInicio { get; set; }
        public DateTime Enq_FechaCierre { get; set; }
        public bool Enq_PorHijo { get; set; }
        public bool Enq_MostrarResultados { get; set; }
        public string? Estado { get; set; }
        public int Pendientes { get; set; }
        public DateTime? FechaRespuesta { get; set; }
        public bool Silenciado { get; set; }
    }

    public class PR_Portal_EncuestaDetalleResult
    {
        public int Eqp_Id { get; set; }
        public string? Eqp_Texto { get; set; }
        public bool Eqp_Multiple { get; set; }
        public int Eqo_Id { get; set; }
        public string? Eqo_Texto { get; set; }
        public bool Elegida { get; set; }
        public int? Votos { get; set; }
        public int? Respondieron { get; set; }
    }
}
