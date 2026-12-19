using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs.finansas;

namespace Gestion.Colegial.Business.Interfaces.ModuloFinanzas
{
    public interface ICajaCobrosService
    {
        Task<Answer> PrevisualizarAbono(int alumnoId, decimal monto);
        Task<Answer> AudienciaOpciones(int? nivelId, int? gradoId);
        Task<Answer> PagosMasivosPrevisualizar(PagoMasivoPrevisualizarDto obj);
        Task<Answer> PagosMasivosAplicar(PagoMasivoAplicarDto obj);
        Task<Answer> PagosMasivosListar();
        Task<Answer> CargosMasivosPrevisualizar(CargoMasivoPrevisualizarDto obj);
        Task<Answer> CargosMasivosGenerar(CargoMasivoGenerarDto obj);
        Task<Answer> EstadoCuentaLote(EstadoCuentaLoteDto obj);
        Task<Answer> PlanesListar(int? alumnoId);
        Task<Answer> PlanCrear(PlanPagoCrearDto obj);
        Task<Answer> PlanCancelar(PlanPagoCancelarDto obj);
        Task<Answer> PromesasListar(int? alumnoId);
        Task<Answer> PromesaCrear(PromesaPagoCrearDto obj);
        Task<Answer> PromesaCancelar(PromesaPagoCancelarDto obj);
    }
}
