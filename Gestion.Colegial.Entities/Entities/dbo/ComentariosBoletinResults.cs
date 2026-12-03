using System;

namespace Gestion.Colegial.Entities.Entities
{
    /// <summary>Código del banco de comentarios del boletín (script 102).</summary>
    public class ComentarioBancoResult
    {
        public int Cbo_Id { get; set; }
        public int Cca_Id { get; set; }
        public string Cca_Nombre { get; set; }
        public int Cca_Orden { get; set; }
        public string Cbo_Codigo { get; set; }
        public string Cbo_Texto { get; set; }
        public bool Cbo_EsActivo { get; set; }
        public int Usos { get; set; }
    }

    public class ComentarioCategoriaResult
    {
        public int Cca_Id { get; set; }
        public string Cca_Nombre { get; set; }
        public int Cca_Orden { get; set; }
        public int Codigos { get; set; }
    }

    public class ComentarioConfigResult
    {
        public int MaxCodigos { get; set; }
        public int MaxTexto { get; set; }
    }

    /// <summary>Resultado de una escritura: Id y "guardado" / "quitado".</summary>
    public class ComentarioEscrituraResult
    {
        public int Id { get; set; }
        public string Estado { get; set; }
    }

    /// <summary>Alumno de la lista de captura con su comentario (Codigos = JSON [{Id, Codigo, Texto}]).</summary>
    public class ComentarioCapturaResult
    {
        public int Alu_Id { get; set; }
        public string Alu_NombreCompleto { get; set; }
        public int? Cbl_Id { get; set; }
        public string Cbl_Texto { get; set; }
        public string Codigos { get; set; }
        public int? Mat_Id { get; set; }
        public int Sem_Id { get; set; }
        public int Anio { get; set; }
    }

    /// <summary>Sección del año en la que el usuario escribe el comentario general.</summary>
    public class ComentarioSeccionResult
    {
        public int Sea_Id { get; set; }
        public string Seccion { get; set; }
        public int Anio { get; set; }
        public string Guia { get; set; }
        public int Alumnos { get; set; }
    }

    /// <summary>Comentario de un alumno para el boletín (Mat_Id null = comentario general).</summary>
    public class ComentarioAlumnoResult
    {
        public int Cbl_Id { get; set; }
        public int Sem_Id { get; set; }
        public string Sem_Descripcion { get; set; }
        public int Pac_Id { get; set; }
        public string Pac_Descripcion { get; set; }
        public int? Mat_Id { get; set; }
        public string Mat_Nombre { get; set; }
        public string Cbl_Texto { get; set; }
        public string Codigos { get; set; }
        public string Autor { get; set; }
        public bool Publicado { get; set; }
        public DateTime? Fecha { get; set; }
    }
}
