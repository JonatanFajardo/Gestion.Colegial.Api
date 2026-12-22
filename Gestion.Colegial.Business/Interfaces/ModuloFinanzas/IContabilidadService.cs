using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs.finansas;

namespace Gestion.Colegial.Business.Interfaces.ModuloFinanzas
{
    public interface IContabilidadService
    {
        Task<Answer> OtrosIngresosListar(DateTime? desde, DateTime? hasta, int? categoriaId, int? formaPagoId);
        Task<Answer> OtroIngresoHistorial(int id);
        Task<Answer> CategoriasIngresoListar(int? anio);
        Task<Answer> OtroIngresoGuardar(OtroIngresoGuardarDto obj);
        Task<Answer> OtroIngresoAnular(OtroIngresoAnularDto obj);
        Task<Answer> CategoriaIngresoGuardar(CategoriaIngresoGuardarDto obj);

        Task<Answer> NominaCerrar(NominaCerrarDto obj);
        Task<Answer> NominaPlanilla(int anio, int semestre, int mes);
        Task<Answer> NominaPlanillas(int anio);
        Task<Answer> NominaPagoRegistrar(NominaPagoRegistrarDto obj);
        Task<Answer> NominaPagoLote(NominaPagoLoteDto obj);
        Task<Answer> NominaPagoAnular(NominaPagoAnularDto obj);
        Task<Answer> NominaPagoHistorial(int? detalleId, int? empId, int? anio);
        Task<Answer> NominaSaldos(int anio);

        Task<Answer> DatosCorreoCobro(int alumnoId, int pagoId);
    }
}
