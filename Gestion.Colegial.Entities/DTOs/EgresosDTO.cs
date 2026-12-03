namespace Gestion.Colegial.Entities.DTOs
{
    // Gastos, depósitos al banco y presupuesto (script 095). Usuario lo pone la API con el usuario firmado.

    public abstract class EgresosEscritorDTO
    {
        public int? Usuario { get; set; }
    }

    public class CategoriaGastoGuardarDTO : EgresosEscritorDTO
    {
        public int Cga_Id { get; set; }
        public string? Cga_Codigo { get; set; }
        public string? Cga_Nombre { get; set; }
        public string? Cga_Descripcion { get; set; }
        public bool Cga_EsActiva { get; set; } = true;
    }

    /// <summary>Gas_Id 0 = registrar; mayor que 0 = corregir. Confirmado = acepta un monto mayor que el efectivo sin depositar.</summary>
    public class GastoGuardarDTO : EgresosEscritorDTO
    {
        public int Gas_Id { get; set; }
        public int Cga_Id { get; set; }
        public int Fpa_Id { get; set; }
        public DateTime? Gas_Fecha { get; set; }
        public decimal Gas_Monto { get; set; }
        public string? Gas_Descripcion { get; set; }
        public string? Gas_Proveedor { get; set; }
        public string? Gas_Factura { get; set; }
        public string? Gas_Referencia { get; set; }
        public string? Gas_Nota { get; set; }
        public bool Confirmado { get; set; }
    }

    /// <summary>Anular un gasto (Id = Gas_Id) o un depósito (Id = Dep_Id) con motivo.</summary>
    public class EgresoAnularDTO : EgresosEscritorDTO
    {
        public int Id { get; set; }
        public string? Motivo { get; set; }
    }

    public class CuentaBancoGuardarDTO : EgresosEscritorDTO
    {
        public int Cba_Id { get; set; }
        public string? Cba_Banco { get; set; }
        public string? Cba_Numero { get; set; }
        public string? Cba_Nombre { get; set; }
        public bool Cba_EsActiva { get; set; } = true;
    }

    public class DepositoGuardarDTO : EgresosEscritorDTO
    {
        public int Cba_Id { get; set; }
        public DateTime? Dep_Fecha { get; set; }
        public decimal Dep_Monto { get; set; }
        public string? Dep_Referencia { get; set; }
        public string? Dep_Nota { get; set; }
        public bool Confirmado { get; set; }
    }

    /// <summary>Tipo: G = categoría de gasto (RefId = Cga_Id) · I = concepto de pago (RefId = Cpa_Id).</summary>
    public class PresupuestoGuardarDTO : EgresosEscritorDTO
    {
        public int Anio { get; set; }
        public string? Tipo { get; set; }
        public int RefId { get; set; }
        public decimal Monto { get; set; }
        public string? Nota { get; set; }
        /// <summary>Vacío = monto del año; 1 a 4 = monto de ese trimestre.</summary>
        public int? Trimestre { get; set; }
    }

    /// <summary>Saldo inicial de efectivo sin depositar (script 107): fecha, monto y motivo; se registra una sola vez.</summary>
    public class SaldoInicialGuardarDTO : EgresosEscritorDTO
    {
        public DateTime? Fecha { get; set; }
        public decimal Monto { get; set; }
        public string? Motivo { get; set; }
    }

    public class PresupuestoQuitarDTO : EgresosEscritorDTO
    {
        public int Pre_Id { get; set; }
    }

    /// <summary>Cerrar (Cerrar = true) o reabrir con motivo un mes.</summary>
    public class MesContableCambiarDTO : EgresosEscritorDTO
    {
        public int Anio { get; set; }
        public int Mes { get; set; }
        public bool Cerrar { get; set; }
        public string? Motivo { get; set; }
    }
}
