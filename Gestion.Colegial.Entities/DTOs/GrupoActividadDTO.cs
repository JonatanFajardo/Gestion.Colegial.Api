namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>
    /// Quién escribe y qué puede (script 097). La API pone UsuId, EmpId y las banderas con el usuario
    /// firmado: lo que mande el ADM se ignora en modo seguro.
    /// </summary>
    public abstract class GrupoEscritorDTO
    {
        public int? UsuId { get; set; }
        public int? EmpId { get; set; }
        public bool PuedeEditar { get; set; }
        public bool PuedeMiembros { get; set; }
        public bool VerRestringidos { get; set; }
    }

    /// <summary>Crear (Gru_Id vacío) o editar un grupo.</summary>
    public class GrupoGuardarDTO : GrupoEscritorDTO
    {
        public int? Gru_Id { get; set; }
        public int Ani_Id { get; set; }
        public string? Gru_Tipo { get; set; }
        public string? Gru_Nombre { get; set; }
        public string? Gru_Descripcion { get; set; }
        public int? Emp_Id { get; set; }
        public string? Gru_Horario { get; set; }
        public string? Gru_Lugar { get; set; }
        public int? Gru_Cupo { get; set; }
        public bool Gru_Restringido { get; set; }
        public bool Gru_EsActivo { get; set; } = true;
        public bool Gru_ReglaReprobadas { get; set; }
        public decimal? Gru_ReglaPromedioMin { get; set; }
        public bool Gru_ReglaDisciplina { get; set; }
    }

    public class GrupoEliminarDTO : GrupoEscritorDTO
    {
        public int Gru_Id { get; set; }
    }

    public class GrupoCopiarDTO : GrupoEscritorDTO
    {
        public int Ani_Origen { get; set; }
        public int Ani_Destino { get; set; }
    }

    public class GrupoMiembroAgregarDTO : GrupoEscritorDTO
    {
        public int Gru_Id { get; set; }
        public int Alu_Id { get; set; }
        public string? Gmi_Papel { get; set; }
        public DateTime? Gmi_FechaAlta { get; set; }
    }

    public class GrupoMiembroPapelDTO : GrupoEscritorDTO
    {
        public int Gmi_Id { get; set; }
        public string? Gmi_Papel { get; set; }
    }

    public class GrupoMiembroQuitarDTO : GrupoEscritorDTO
    {
        public int Gmi_Id { get; set; }
        public DateTime? Gmi_FechaBaja { get; set; }
        public string? Motivo { get; set; }
    }
}
