namespace Gestion.Colegial.Entities.Entities
{
    /// <summary>Un alumno con lo necesario para su carnet, etiquetas y ficha imprimible (script 105).</summary>
    public class PR_Carnets_AlumnosResult
    {
        public int Alu_Id { get; set; }
        public string? Alumno { get; set; }
        public string? Nombres { get; set; }
        public string? Apellidos { get; set; }
        public string? Identidad { get; set; }
        public string? Foto { get; set; }
        public string? Sexo { get; set; }
        public DateTime? FechaNacimiento { get; set; }
        public string? Direccion { get; set; }
        public string? Telefono { get; set; }
        public int? Niv_Id { get; set; }
        public string? Nivel { get; set; }
        public int? Cun_Id { get; set; }
        public string? Grado { get; set; }
        public int? Sec_Id { get; set; }
        public string? Seccion { get; set; }
        public string? Curso { get; set; }
        public string? Modalidad { get; set; }
        public string? Estado { get; set; }
        public bool Matriculado { get; set; }
        public int? Ani_Id { get; set; }
        public int? Anio { get; set; }
        public DateTime? AnioFin { get; set; }
        public string? Encargado { get; set; }
        public string? EncargadoParentesco { get; set; }
        public string? EncargadoTelefono { get; set; }
        public string? EncargadoDireccion { get; set; }
        public string? ContactoNombre { get; set; }
        public string? ContactoParentesco { get; set; }
        public string? ContactoTelefono { get; set; }
    }
}
