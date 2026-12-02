namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>Base de las escrituras de la biblioteca: el usuario lo pone el servidor.</summary>
    public class BibliotecaEscritorDTO
    {
        public int? Usuario { get; set; }
    }

    public class BibliotecaTituloDTO : BibliotecaEscritorDTO
    {
        public int? Bti_Id { get; set; }
        public string? Titulo { get; set; }
        public string? Autores { get; set; }
        public string? Isbn { get; set; }
        public string? Editorial { get; set; }
        public int? AnioPublicacion { get; set; }
        public int? Mat_Id { get; set; }
        public string? Categoria { get; set; }
        public string? Tipo { get; set; }
        public string? Resumen { get; set; }
    }

    public class BibliotecaEjemplaresDTO : BibliotecaEscritorDTO
    {
        public int Bti_Id { get; set; }
        public string? Codigo { get; set; }
        public int Cantidad { get; set; } = 1;
        public string? Ubicacion { get; set; }
    }

    public class BibliotecaEjemplarDTO : BibliotecaEscritorDTO
    {
        public int Bej_Id { get; set; }
        public string? Codigo { get; set; }
        public string? Estado { get; set; }
        public string? Ubicacion { get; set; }
        public string? Nota { get; set; }
    }

    /// <summary>Prestar o reservar: un alumno o un empleado.</summary>
    public class BibliotecaLectorDTO : BibliotecaEscritorDTO
    {
        public int Bej_Id { get; set; }
        public int Bti_Id { get; set; }
        public int? Alu_Id { get; set; }
        public int? Emp_Id { get; set; }
    }

    public class BibliotecaDevolverDTO : BibliotecaEscritorDTO
    {
        public int Bpr_Id { get; set; }
        public string? EstadoEjemplar { get; set; }
    }

    /// <summary>Renovar, quitar de la cola, cargar multa o quitar un título.</summary>
    public class BibliotecaIdDTO : BibliotecaEscritorDTO
    {
        public int Id { get; set; }
    }

    public class BibliotecaSeccionDTO : BibliotecaEscritorDTO
    {
        public int Sea_Id { get; set; }
        public int Bti_Id { get; set; }
    }

    public class BibliotecaCondonarDTO : BibliotecaEscritorDTO
    {
        public int Bpr_Id { get; set; }
        public string? Motivo { get; set; }
    }

    public class BibliotecaReglasDTO : BibliotecaEscritorDTO
    {
        public int DiasAlumno { get; set; }
        public int DiasEmpleado { get; set; }
        public int RenovacionesAlumno { get; set; }
        public int RenovacionesEmpleado { get; set; }
        public int MaxAlumno { get; set; }
        public int MaxEmpleado { get; set; }
        public int DiasApartado { get; set; }
        public decimal MultaDia { get; set; }
        public decimal? TopeMulta { get; set; }
    }
}
