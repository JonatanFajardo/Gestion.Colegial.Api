namespace Gestion.Colegial.Entities.DTOs.finansas
{
    // Otros ingresos, pagos de nómina y datos para correos de cobro (scripts 122-124).
    // UsuarioId lo pone la API con el usuario firmado, nunca el navegador.

    public class OtroIngresoGuardarDto
    {
        public int Id { get; set; }
        public int CategoriaId { get; set; }
        public int FormaPagoId { get; set; }
        public DateTime? Fecha { get; set; }
        public decimal Monto { get; set; }
        public string? Descripcion { get; set; }
        public string? Pagador { get; set; }
        public string? Referencia { get; set; }
        public string? Nota { get; set; }
        public int UsuarioId { get; set; }
    }

    public class OtroIngresoAnularDto
    {
        public int Id { get; set; }
        public string? Motivo { get; set; }
        public int UsuarioId { get; set; }
    }

    public class CategoriaIngresoGuardarDto
    {
        public int Id { get; set; }
        public string? Nombre { get; set; }
        public string? Descripcion { get; set; }
        public bool EsActiva { get; set; } = true;
        public int UsuarioId { get; set; }
    }

    public class NominaLineaDto
    {
        public int EmpId { get; set; }
        public string? Nombre { get; set; }
        public int Periodos { get; set; }
        public decimal Bruto { get; set; }
        public decimal Deducciones { get; set; }
        public decimal Neto { get; set; }
        public decimal? Horas { get; set; }
    }

    public class NominaCerrarDto
    {
        public int Anio { get; set; }
        public int Semestre { get; set; }
        public int Mes { get; set; }
        public string? Nota { get; set; }
        public List<NominaLineaDto> Lineas { get; set; } = new();
        public int UsuarioId { get; set; }
    }

    public class NominaPagoRegistrarDto
    {
        public int DetalleId { get; set; }
        public DateTime? Fecha { get; set; }
        public decimal Monto { get; set; }
        public int FormaPagoId { get; set; }
        public string? Referencia { get; set; }
        public string? Nota { get; set; }
        public int UsuarioId { get; set; }
    }

    public class NominaPagoLoteDto
    {
        public int PlanillaId { get; set; }
        public DateTime? Fecha { get; set; }
        public int FormaPagoId { get; set; }
        public string? Referencia { get; set; }
        /// <summary>Vacío = todos los que tienen saldo.</summary>
        public List<int>? Detalles { get; set; }
        public int UsuarioId { get; set; }
    }

    public class NominaPagoAnularDto
    {
        public int PagoId { get; set; }
        public string? Motivo { get; set; }
        public int UsuarioId { get; set; }
    }
}
