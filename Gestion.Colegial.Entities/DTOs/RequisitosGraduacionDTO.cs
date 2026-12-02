namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>
    /// Una acción de los requisitos de graduación (script 096): guardar, activar, copiar o quitar un plan
    /// o etapa; guardar o quitar un requisito; guardar un tipo de horas; registrar o quitar horas; marcar
    /// un requisito manual; eximir o retirar una exención. Quién escribe (Usuario) y sus permisos
    /// (PuedeEditar = "Editar planes de graduación", PuedeAvance = "Avance de graduación") los fija la API
    /// con el usuario firmado; el procedimiento los vuelve a validar.
    /// </summary>
    public class GraduacionAccionDTO
    {
        /// <summary>Plan, requisito, tipo de horas o registro de horas, según la acción (0 = nuevo).</summary>
        public int Id { get; set; }
        public int? PadreId { get; set; }
        public int? Cur_Id { get; set; }
        public int? Alu_Id { get; set; }
        public int? Rqg_Id { get; set; }
        public int? Chg_Id { get; set; }
        public int? TDoc_Id { get; set; }
        public string? Nombre { get; set; }
        public string? Descripcion { get; set; }
        /// <summary>todos | alguno | al_menos | al_menos_creditos</summary>
        public string? Operador { get; set; }
        public int? Cantidad { get; set; }
        public bool UsaCreditos { get; set; }
        public int? CreditosRequeridos { get; set; }
        public bool EsNegado { get; set; }
        /// <summary>materia | horas | documento | manual</summary>
        public string? Tipo { get; set; }
        /// <summary>Materias separadas por coma (un requisito por materia).</summary>
        public string? Materias { get; set; }
        public decimal? NotaMinima { get; set; }
        public decimal? Horas { get; set; }
        public int Creditos { get; set; } = 1;
        public bool EsObligatorio { get; set; } = true;
        /// <summary>Activar o desactivar, marcar o desmarcar, eximir o retirar.</summary>
        public bool Activo { get; set; } = true;
        public DateTime? Fecha { get; set; }
        /// <summary>Motivo de la exención, observación o actividad de las horas.</summary>
        public string? Texto { get; set; }
        public int? Usuario { get; set; }
        public bool PuedeEditar { get; set; }
        public bool PuedeAvance { get; set; }
    }
}
