namespace Gestion.Colegial.Entities.Entities
{
    /// <summary>Plan de graduación o etapa (script 096).</summary>
    public class PR_Graduacion_PlanResult
    {
        public int Pgr_Id { get; set; }
        public int? Pgr_PadreId { get; set; }
        public int? Cur_Id { get; set; }
        public string? Cur_Nombre { get; set; }
        public string? Pgr_Nombre { get; set; }
        public string? Pgr_Descripcion { get; set; }
        public string? Pgr_Operador { get; set; }
        public int? Pgr_Cantidad { get; set; }
        public bool Pgr_UsaCreditos { get; set; }
        public int? Pgr_CreditosRequeridos { get; set; }
        public bool Pgr_EsNegado { get; set; }
        public int Pgr_Orden { get; set; }
        public bool Pgr_EsActivo { get; set; }
        public int Nivel { get; set; }
        public int Requisitos { get; set; }
        public int Etapas { get; set; }
        public int? Candidatos { get; set; }
        public int? Cumplen { get; set; }
        public DateTime? Pgr_FechaModifica { get; set; }
        public DateTime? Pgr_FechaRegistra { get; set; }
    }

    /// <summary>Requisito de un plan o etapa.</summary>
    public class PR_Graduacion_RequisitoResult
    {
        public int Rqg_Id { get; set; }
        public int Pgr_Id { get; set; }
        public string? Rqg_Tipo { get; set; }
        public string? Rqg_Descripcion { get; set; }
        public int? Mat_Id { get; set; }
        public string? Mat_Nombre { get; set; }
        public decimal? Rqg_NotaMinima { get; set; }
        public int? Chg_Id { get; set; }
        public string? Chg_Nombre { get; set; }
        public decimal? Rqg_HorasRequeridas { get; set; }
        public int? TDoc_Id { get; set; }
        public string? TDoc_Descripcion { get; set; }
        public int Rqg_Creditos { get; set; }
        public bool Rqg_EsObligatorio { get; set; }
        public bool Rqg_EsNegado { get; set; }
        public int Exenciones { get; set; }
    }

    /// <summary>Tipo de horas (TES, práctica profesional…).</summary>
    public class PR_Graduacion_ConceptoResult
    {
        public int Chg_Id { get; set; }
        public string? Chg_Nombre { get; set; }
        public bool Chg_EsActivo { get; set; }
        public int Requisitos { get; set; }
        public int Alumnos { get; set; }
    }

    /// <summary>Opción de una lista (carreras, grados, secciones, materias, documentos, tipos de horas).</summary>
    public class PR_Graduacion_OpcionResult
    {
        public int Id { get; set; }
        public string? Texto { get; set; }
    }

    /// <summary>Avance de un alumno: si cumple los planes de su carrera y qué le falta.</summary>
    public class PR_Graduacion_AvanceResult
    {
        public int Alu_Id { get; set; }
        public string? Alumno { get; set; }
        public string? Per_Identidad { get; set; }
        public int? Cur_Id { get; set; }
        public string? Carrera { get; set; }
        public int? Cun_Id { get; set; }
        public string? Grado { get; set; }
        public int? Sec_Id { get; set; }
        public string? Seccion { get; set; }
        public int? Est_Id { get; set; }
        public string? Est_Descripcion { get; set; }
        public bool EsCandidato { get; set; }
        public bool CarreraGradua { get; set; }
        /// <summary>sin_plan | completo | incompleto | no_aplica</summary>
        public string? Estado { get; set; }
        public int Planes { get; set; }
        public int PlanesCompletos { get; set; }
        public int Requisitos { get; set; }
        public int Cumplidos { get; set; }
        public int Exenciones { get; set; }
        public string? Faltantes { get; set; }
    }

    /// <summary>Una línea del avance (plan, etapa o requisito) de app.FN_Graduacion_Evaluar.</summary>
    public class PR_Graduacion_LineaResult
    {
        public int Alu_Id { get; set; }
        public string? Linea { get; set; }
        public int Id { get; set; }
        public int? PadreId { get; set; }
        public int? RaizId { get; set; }
        public int Nivel { get; set; }
        public int Orden { get; set; }
        public string? Nombre { get; set; }
        public string? Descripcion { get; set; }
        public string? Operador { get; set; }
        public int? Cantidad { get; set; }
        public int? CreditosRequeridos { get; set; }
        public bool EsNegado { get; set; }
        public bool EsObligatorio { get; set; }
        public string? Tipo { get; set; }
        public int? RefId { get; set; }
        public int? Creditos { get; set; }
        public string? Estado { get; set; }
        public bool Cumple { get; set; }
        public decimal? Valor { get; set; }
        public decimal? Meta { get; set; }
        public string? Detalle { get; set; }
        public int? Logrados { get; set; }
        public int? Total { get; set; }
        public int? CreditosGanados { get; set; }
        public string? Motivo { get; set; }
        public string? Faltante { get; set; }
        /// <summary>Quién eximió el requisito y cuándo (solo en el avance del alumno; script 121).</summary>
        public string? EximidoPor { get; set; }
        public DateTime? EximidoFecha { get; set; }
    }

    /// <summary>Horas registradas de un alumno.</summary>
    public class PR_Graduacion_HoraResult
    {
        public int Hrg_Id { get; set; }
        public int Alu_Id { get; set; }
        public int Chg_Id { get; set; }
        public string? Chg_Nombre { get; set; }
        public DateTime Hrg_Fecha { get; set; }
        public decimal Hrg_Horas { get; set; }
        public string? Hrg_Detalle { get; set; }
        public string? Usuario { get; set; }
        public DateTime? Hrg_FechaRegistra { get; set; }
    }

    /// <summary>Cambio en un plan o en el avance de un alumno.</summary>
    public class PR_Graduacion_HistorialResult
    {
        public int Pgh_Id { get; set; }
        public int? Pgr_Id { get; set; }
        public string? Pgr_Nombre { get; set; }
        public int? Alu_Id { get; set; }
        public string? Alumno { get; set; }
        public string? Pgh_Accion { get; set; }
        public string? Pgh_Detalle { get; set; }
        public string? Usuario { get; set; }
        public DateTime Pgh_Fecha { get; set; }
    }

    /// <summary>Respuesta de una escritura.</summary>
    public class PR_Graduacion_EscrituraResult
    {
        public int Id { get; set; }
        public string? Mensaje { get; set; }
    }
}
