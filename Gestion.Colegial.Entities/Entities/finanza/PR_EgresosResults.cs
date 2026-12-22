namespace Gestion.Colegial.Entities.Entities
{
    // Gastos, depósitos al banco y presupuesto (script 095). Los nombres siguen las columnas de los procedimientos.

    /// <summary>Respuesta de toda escritura: Estado = registrado · corregido · anulado · guardado · creado · revisado ·
    /// quitado · cerrado · reabierto · sin-cambios · confirmar (pide confirmar un monto mayor que el efectivo sin depositar).</summary>
    public class PR_Egresos_EscrituraResult
    {
        public int Id { get; set; }
        public string Estado { get; set; }
        public string? Mensaje { get; set; }
    }

    public class PR_CategoriasGasto_ListarResult
    {
        public int Cga_Id { get; set; }
        public string? Cga_Codigo { get; set; }
        public string Cga_Nombre { get; set; }
        public string? Cga_Descripcion { get; set; }
        public bool Cga_EsActiva { get; set; }
        public int GastosAnio { get; set; }
        public decimal MontoAnio { get; set; }
        public int GastosTotal { get; set; }
    }

    public class PR_Gastos_ListarResult
    {
        public int Gas_Id { get; set; }
        public DateTime Gas_Fecha { get; set; }
        public decimal Gas_Monto { get; set; }
        public string Gas_Descripcion { get; set; }
        public string? Gas_Proveedor { get; set; }
        public string? Gas_Factura { get; set; }
        public string? Gas_Referencia { get; set; }
        public string? Gas_Nota { get; set; }
        public int Cga_Id { get; set; }
        public string Categoria { get; set; }
        public string? CategoriaCodigo { get; set; }
        public int Fpa_Id { get; set; }
        public string FormaPago { get; set; }
        public bool EsEfectivo { get; set; }
        public bool Gas_EsAnulado { get; set; }
        public string? Gas_MotivoAnulacion { get; set; }
        public DateTime? Gas_FechaAnulacion { get; set; }
        public string? UsuarioAnula { get; set; }
        public string? UsuarioRegistra { get; set; }
        public DateTime Gas_FechaRegistra { get; set; }
        public string? UsuarioModifica { get; set; }
        public DateTime? Gas_FechaModifica { get; set; }
        public bool MesCerrado { get; set; }
    }

    public class PR_Gastos_ResumenResult
    {
        public decimal GastadoMes { get; set; }
        public int CantidadMes { get; set; }
        public decimal GastadoMesAnterior { get; set; }
        public decimal GastadoAnio { get; set; }
        public string? CategoriaPrincipal { get; set; }
        public decimal CategoriaPrincipalMonto { get; set; }
        public decimal CategoriaPrincipalPct { get; set; }
        public decimal EfectivoSinDepositar { get; set; }
    }

    public class PR_EgresosHistorial_ListarResult
    {
        public int Ehi_Id { get; set; }
        public string Ehi_Accion { get; set; }
        public string? Ehi_Detalle { get; set; }
        public DateTime Ehi_Fecha { get; set; }
        public string? Usuario { get; set; }
    }

    public class PR_Gastos_PorCategoriaResult
    {
        public int Cga_Id { get; set; }
        public string? Codigo { get; set; }
        public string Categoria { get; set; }
        public int Cantidad { get; set; }
        public decimal Total { get; set; }
        public decimal MayorGasto { get; set; }
        public decimal? Porcentaje { get; set; }
    }

    public class PR_CuentasBanco_ListarResult
    {
        public int Cba_Id { get; set; }
        public string Cba_Banco { get; set; }
        public string Cba_Numero { get; set; }
        public string? Cba_Nombre { get; set; }
        public bool Cba_EsActiva { get; set; }
        public string Cuenta { get; set; }
        public int Depositos { get; set; }
        public decimal MontoDepositado { get; set; }
        public DateTime? UltimoDeposito { get; set; }
    }

    public class PR_Depositos_ListarResult
    {
        public int Dep_Id { get; set; }
        public DateTime Dep_Fecha { get; set; }
        public decimal Dep_Monto { get; set; }
        public string Dep_Referencia { get; set; }
        public string? Dep_Nota { get; set; }
        public int Cba_Id { get; set; }
        public string Banco { get; set; }
        public string NumeroCuenta { get; set; }
        public string Cuenta { get; set; }
        public bool Dep_EsAnulado { get; set; }
        public string? Dep_MotivoAnulacion { get; set; }
        public DateTime? Dep_FechaAnulacion { get; set; }
        public string? UsuarioAnula { get; set; }
        public string? UsuarioRegistra { get; set; }
        public DateTime Dep_FechaRegistra { get; set; }
        public bool MesCerrado { get; set; }
    }

    public class PR_Depositos_EfectivoResult
    {
        public decimal EfectivoSinDepositar { get; set; }
        public decimal CobradoEfectivoMes { get; set; }
        public decimal GastosEfectivoMes { get; set; }
        public decimal DepositadoMes { get; set; }
        public int DepositosMes { get; set; }
        public DateTime? UltimoDepositoFecha { get; set; }
        public decimal? UltimoDepositoMonto { get; set; }
        public string? UltimoDepositoCuenta { get; set; }
        public int? DiasDesdeUltimo { get; set; }
        public int CuentasActivas { get; set; }
        public DateTime? SaldoInicialFecha { get; set; }
        public decimal? SaldoInicialMonto { get; set; }
        public string? SaldoInicialMotivo { get; set; }
    }

    public class PR_SaldoInicialEfectivoResult
    {
        public int Sie_Id { get; set; }
        public DateTime Sie_Fecha { get; set; }
        public decimal Sie_Monto { get; set; }
        public string Sie_Motivo { get; set; }
        public DateTime Sie_FechaRegistra { get; set; }
        public string? RegistradoPor { get; set; }
    }

    public class PR_Depositos_ConciliacionResult
    {
        public DateTime Periodo { get; set; }
        public string Etiqueta { get; set; }
        public decimal EfectivoCobrado { get; set; }
        public decimal GastosEfectivo { get; set; }
        public decimal Depositado { get; set; }
        public decimal Diferencia { get; set; }
        public decimal PorDepositar { get; set; }
        public int Depositos { get; set; }
        public decimal SaldoInicial { get; set; }
        public decimal SaldoApertura { get; set; }
    }

    public class PR_MesesContables_ListarResult
    {
        public int Mes { get; set; }
        public string NombreMes { get; set; }
        public bool EstaCerrado { get; set; }
        public DateTime? FechaCierre { get; set; }
        public string? UsuarioCierra { get; set; }
        public DateTime? FechaReapertura { get; set; }
        public string? UsuarioReabre { get; set; }
        public string? MotivoReapertura { get; set; }
        public bool EsFuturo { get; set; }
        public bool YaTermino { get; set; }
        public decimal Gastos { get; set; }
        public int CantidadGastos { get; set; }
        public decimal Depositado { get; set; }
        public int CantidadDepositos { get; set; }
    }

    public class PR_Presupuesto_EjecucionResult
    {
        public int? Pre_Id { get; set; }
        public string Pre_Tipo { get; set; }
        public int RefId { get; set; }
        public string? Codigo { get; set; }
        public string Nombre { get; set; }
        public bool TienePresupuesto { get; set; }
        public decimal Presupuestado { get; set; }
        public decimal RealMonto { get; set; }
        public decimal Diferencia { get; set; }
        public decimal? PorcentajeUsado { get; set; }
        public string Estado { get; set; }
        public string? Pre_Nota { get; set; }
        public string? UsuarioCambio { get; set; }
        public DateTime? FechaCambio { get; set; }
        public int? Trimestre { get; set; }
        /// <summary>anual | trimestres | ninguno</summary>
        public string? TipoPresupuesto { get; set; }
    }

    public class PR_Finanza_IngresosEgresosResult
    {
        public int Mes { get; set; }
        public string NombreMes { get; set; }
        public decimal Ingresos { get; set; }
        public decimal Egresos { get; set; }
        public decimal Resultado { get; set; }
        public decimal ResultadoAcumulado { get; set; }
        public decimal? Margen { get; set; }
        /// <summary>Ingresos = cobranza + otros ingresos (script 122).</summary>
        public decimal IngresosCobranza { get; set; }
        public decimal IngresosOtros { get; set; }
    }
}
