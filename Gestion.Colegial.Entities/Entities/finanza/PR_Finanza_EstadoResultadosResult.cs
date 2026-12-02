namespace Gestion.Colegial.Entities.Entities
{
    public partial class PR_Finanza_EstadoResultadosResult
    {
        public string Concepto { get; set; }
        public decimal Monto { get; set; }
        /// <summary>Ingreso · Gasto · Total · Resultado · Informativo (script 095).</summary>
        public string Tipo { get; set; }
    }
}
