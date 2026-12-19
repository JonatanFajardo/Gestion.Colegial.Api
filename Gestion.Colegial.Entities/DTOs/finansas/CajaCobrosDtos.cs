namespace Gestion.Colegial.Entities.DTOs.finansas
{
    /// <summary>Corte opcional por Nivel → Grado → Sección (vacío = todos).</summary>
    public class AudienciaFiltroDto
    {
        public int? NivelId { get; set; }
        public int? GradoId { get; set; }
        public int? SeccionId { get; set; }
    }

    /// <summary>Vista previa de un pago masivo. Modo: "Fijo" (mismo monto a cada alumno) o "Total" (cubre toda la deuda de cada uno).</summary>
    public class PagoMasivoPrevisualizarDto : AudienciaFiltroDto
    {
        public string Modo { get; set; } = "Fijo";
        public decimal? Monto { get; set; }
        public bool SoloConDeuda { get; set; } = true;
    }

    public class PagoMasivoAplicarDto
    {
        public List<int> Alumnos { get; set; } = new();
        public string Modo { get; set; } = "Fijo";
        public decimal? Monto { get; set; }
        public int FormaPagoId { get; set; }
        public string Tipo { get; set; } = string.Empty;
        public string? Descripcion { get; set; }
        public string? Referencia { get; set; }
        public string? Filtro { get; set; }
        public int UsuarioId { get; set; }
    }

    public class CargoMasivoPrevisualizarDto : AudienciaFiltroDto
    {
        public int ConceptoId { get; set; }
        public decimal Monto { get; set; }
        public DateTime? FechaVencimiento { get; set; }
    }

    public class CargoMasivoGenerarDto
    {
        public List<int> Alumnos { get; set; } = new();
        public int ConceptoId { get; set; }
        public decimal Monto { get; set; }
        public DateTime FechaVencimiento { get; set; }
        public string? Comentario { get; set; }
        public int UsuarioId { get; set; }
    }

    /// <summary>Estados de cuenta de varios alumnos. Modo: "Saldo" (con saldo pendiente), "Morosos" (con cargos vencidos) o "Todos".</summary>
    public class EstadoCuentaLoteDto : AudienciaFiltroDto
    {
        public List<int>? Alumnos { get; set; }
        public string Modo { get; set; } = "Saldo";
        public bool SoloResumen { get; set; } = true;
    }

    public class CuotaPlanDto
    {
        public DateTime Fecha { get; set; }
        public decimal Monto { get; set; }
    }

    public class PlanPagoCrearDto
    {
        public int AlumnoId { get; set; }
        public List<CuotaPlanDto> Cuotas { get; set; } = new();
        public string? Notas { get; set; }
        public int UsuarioId { get; set; }
    }

    public class PlanPagoCancelarDto
    {
        public int PlanId { get; set; }
        public string? Motivo { get; set; }
        public int UsuarioId { get; set; }
    }

    public class PromesaPagoCrearDto
    {
        public int AlumnoId { get; set; }
        public DateTime Fecha { get; set; }
        public decimal Monto { get; set; }
        public string? Nota { get; set; }
        public int UsuarioId { get; set; }
    }

    public class PromesaPagoCancelarDto
    {
        public int PromesaId { get; set; }
        public string? Motivo { get; set; }
        public int UsuarioId { get; set; }
    }
}
