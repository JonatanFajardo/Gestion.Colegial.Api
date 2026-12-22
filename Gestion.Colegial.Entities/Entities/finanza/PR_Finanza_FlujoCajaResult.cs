namespace Gestion.Colegial.Entities.Entities
{
    public partial class PR_Finanza_FlujoCajaResult
    {
        public int Mes { get; set; }
        public string NombreMes { get; set; }
        public decimal TotalIngresos { get; set; }
        public decimal TotalPendiente { get; set; }
        public decimal SaldoNeto { get; set; }
        /// <summary>De TotalIngresos, lo que no es cobranza (script 122).</summary>
        public decimal OtrosIngresos { get; set; }
    }
}
