namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>
    /// Cuerpos de las acciones de tareas, plan de clases y calendario del paquete docente-calendario
    /// (scripts 119-121). Usuario y EmpId los fija el servidor con el usuario firmado.
    /// </summary>
    public class TareaCrearDTO
    {
        public List<int> Hor_Ids { get; set; } = new List<int>();
        public string? Tar_Titulo { get; set; }
        public string? Tar_Descripcion { get; set; }
        public DateTime Tar_FechaEntrega { get; set; }
        public decimal Tar_Punteo { get; set; } = 100;
        public int? Usuario { get; set; }
        public int? EmpId { get; set; }
    }

    public class TareaActualizarDTO
    {
        public int Tar_Id { get; set; }
        public string? Tar_Titulo { get; set; }
        public string? Tar_Descripcion { get; set; }
        public DateTime Tar_FechaEntrega { get; set; }
        public decimal Tar_Punteo { get; set; } = 100;
        public string? Tar_Estado { get; set; }
        public int? Usuario { get; set; }
        public int? EmpId { get; set; }
    }

    public class TareaQuitarDTO
    {
        public int Tar_Id { get; set; }
        public int? Usuario { get; set; }
        public int? EmpId { get; set; }
    }

    public class EntregaItemDTO
    {
        public int Alu_Id { get; set; }
        public string? Estado { get; set; }
        public string? Fecha { get; set; }
        public decimal? Nota { get; set; }
        public string? Obs { get; set; }
    }

    public class EntregasGuardarDTO
    {
        public int Tar_Id { get; set; }
        public List<EntregaItemDTO> Items { get; set; } = new List<EntregaItemDTO>();
        public int? Usuario { get; set; }
        public int? EmpId { get; set; }
    }

    public class PlanGuardarDTO
    {
        public int Pla_Id { get; set; }
        public int Hor_Id { get; set; }
        public short Pla_Semana { get; set; }
        public string? Pla_Tema { get; set; }
        public string? Pla_Objetivos { get; set; }
        public string? Pla_Recursos { get; set; }
        public string? Pla_Estado { get; set; }
        public int? Usuario { get; set; }
        public int? EmpId { get; set; }
    }

    public class PlanQuitarDTO
    {
        public int Pla_Id { get; set; }
        public int? Usuario { get; set; }
        public int? EmpId { get; set; }
    }

    public class PlanCopiarDTO
    {
        public int Hor_Id { get; set; }
        public List<int> Destinos { get; set; } = new List<int>();
        public List<int> Semanas { get; set; } = new List<int>();
        public bool Reemplazar { get; set; }
        public bool Confirmar { get; set; }
        public int? Usuario { get; set; }
        public int? EmpId { get; set; }
    }

    /// <summary>Un día del calendario que se repite cada semana ("semana") o cada mes ("mes") hasta una fecha.</summary>
    public class EventoSerieGuardarDTO : EventoCalendarioGuardarDTO
    {
        public string? Repite { get; set; }
        public DateTime? RepiteHasta { get; set; }
    }

    public class EventoSerieAccionDTO
    {
        public int Eve_Id { get; set; }
        public bool Publicar { get; set; }
        public bool DesdeEste { get; set; }
        public int? Usuario { get; set; }
    }
}
