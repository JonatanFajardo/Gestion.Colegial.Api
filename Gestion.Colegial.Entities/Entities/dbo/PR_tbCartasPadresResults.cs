namespace Gestion.Colegial.Entities.Entities
{
    public class PR_tbCartasPlantillas_ListResult
    {
        public int Cpl_Id { get; set; }
        public string Cpl_Nombre { get; set; }
        public string Cpl_Asunto { get; set; }
        public string Cpl_Cuerpo { get; set; }
        public bool Cpl_UsaSaldo { get; set; }
        public DateTime Cpl_Fecha { get; set; }
    }

    /// <summary>Resultado de guardar o quitar: id (mayor que 0) o código negativo (script 103).</summary>
    public class PR_tbCartas_CodigoResult
    {
        public int Codigo { get; set; }
    }

    public class PR_tbCartas_OpcionResult
    {
        public int Id { get; set; }
        public string Nombre { get; set; }
    }

    public class PR_tbCartas_DestinatarioResult
    {
        public int Alu_Id { get; set; }
        public string Alu_Nombre { get; set; }
        public string Alu_Identidad { get; set; }
        public string Nivel { get; set; }
        public string Grado { get; set; }
        public string Seccion { get; set; }
        public string Curso { get; set; }
        public string Estado { get; set; }
        public string Encargado { get; set; }
        public string Encargado_Identidad { get; set; }
        public string Encargado_Telefono { get; set; }
        /// <summary>Vacío si el usuario no puede ver cuentas por cobrar.</summary>
        public decimal? Saldo { get; set; }
        public int? Cuotas { get; set; }
    }

    public class PR_tbCartasEmitidas_ListResult
    {
        public int Cae_Id { get; set; }
        public Guid Cae_Lote { get; set; }
        public string Cae_Plantilla { get; set; }
        public int Alu_Id { get; set; }
        public string Alu_Nombre { get; set; }
        public string Grado { get; set; }
        public string Seccion { get; set; }
        public string Cae_Asunto { get; set; }
        public bool Cae_ConSaldo { get; set; }
        public DateTime Cae_Fecha { get; set; }
        public string Cae_UsuarioNombre { get; set; }
        public int Cae_TotalLote { get; set; }
    }

    public class PR_tbCartasEmitidas_LoteResult
    {
        public int Cae_Id { get; set; }
        public Guid Cae_Lote { get; set; }
        public string Cae_Plantilla { get; set; }
        public int Alu_Id { get; set; }
        public string Alu_Nombre { get; set; }
        public DateTime Cae_Fecha { get; set; }
        public string Cae_UsuarioNombre { get; set; }
        public bool Cae_Bloqueada { get; set; }
        public string Cae_Asunto { get; set; }
        public string Cae_Cuerpo { get; set; }
    }
}
