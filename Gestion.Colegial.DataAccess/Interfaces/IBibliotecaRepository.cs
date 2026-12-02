using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;

namespace Gestion.Colegial.DataAccess.Interfaces
{
    /// <summary>Biblioteca: catálogo, mostrador, cola de reservas, reglas y multas (script 098).</summary>
    public interface IBibliotecaRepository
    {
        Task<Answer> Reglas();
        Task<Answer> Resumen();
        Task<Answer> Titulos();
        Task<Answer> Ejemplares(int? btiId);
        Task<Answer> EjemplarPorCodigo(string codigo);
        Task<Answer> Lectores(string buscar);
        Task<Answer> Prestamos(string estado, int dias);
        Task<Answer> Multas(string? estado);
        Task<Answer> Reservas();
        Task<Answer> Materias();
        Task<Answer> Niveles();
        Task<Answer> Grados(int nivId);
        Task<Answer> Secciones(int cunId);
        Task<Answer> SeccionPrevia(int seaId, int btiId);
        Task<Answer> Alumno(int aluId);
        Task<Answer> Portal(int usuId, int aluId);
        Task<Answer> ReporteAtrasados();
        Task<Answer> ReporteMasPrestados(DateTime desde, DateTime hasta);

        Task<Answer> TituloGuardar(BibliotecaTituloDTO obj);
        Task<Answer> TituloEliminar(BibliotecaIdDTO obj);
        Task<Answer> EjemplaresAgregar(BibliotecaEjemplaresDTO obj);
        Task<Answer> EjemplarEditar(BibliotecaEjemplarDTO obj);
        Task<Answer> Prestar(BibliotecaLectorDTO obj);
        Task<Answer> Devolver(BibliotecaDevolverDTO obj);
        Task<Answer> Renovar(BibliotecaIdDTO obj);
        Task<Answer> PrestarSeccion(BibliotecaSeccionDTO obj);
        Task<Answer> Reservar(BibliotecaLectorDTO obj);
        Task<Answer> ReservaCancelar(BibliotecaIdDTO obj);
        Task<Answer> MultaCargar(BibliotecaIdDTO obj);
        Task<Answer> MultaCondonar(BibliotecaCondonarDTO obj);
        Task<Answer> ReglasGuardar(BibliotecaReglasDTO obj);
    }
}
