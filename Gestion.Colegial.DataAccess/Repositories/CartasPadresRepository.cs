using Gestion.Colegial.DataAccess.Interfaces;
using Gestion.Colegial.Entities;
using Gestion.Colegial.Entities.DTOs;
using Gestion.Colegial.Entities.Entities;
using System.Data;
using System.Data.SqlClient;

namespace Gestion.Colegial.DataAccess.Repositories
{
    /// <summary>Cartas a padres (script 103).</summary>
    public class CartasPadresRepository : RepositoryBase, ICartasPadresRepository
    {
        private static SqlParameter Entero(string nombre, int? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Int32, Value = (object?)valor ?? DBNull.Value };

        private static SqlParameter Texto(string nombre, string? valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.String, Value = string.IsNullOrWhiteSpace(valor) ? DBNull.Value : valor.Trim() };

        private static SqlParameter Bit(string nombre, bool valor) =>
            new SqlParameter() { ParameterName = nombre, DbType = DbType.Boolean, Value = valor };

        public async Task<Answer> Plantillas() =>
            await Read<PR_tbCartasPlantillas_ListResult>("app.PR_tbCartasPlantillas_List", Array.Empty<SqlParameter>());

        public async Task<Answer> GuardarPlantilla(CartaPlantillaDTO obj)
        {
            SqlParameter[] p =
            {
                Entero("@Cpl_Id", obj.Cpl_Id), Texto("@Cpl_Nombre", obj.Cpl_Nombre), Texto("@Cpl_Asunto", obj.Cpl_Asunto),
                new SqlParameter() { ParameterName = "@Cpl_Cuerpo", DbType = DbType.String, Value = (object?)obj.Cpl_Cuerpo ?? DBNull.Value },
                Entero("@Usuario", obj.Usuario)
            };
            return await Search<PR_tbCartas_CodigoResult>("app.PR_tbCartasPlantillas_Guardar", p);
        }

        public async Task<Answer> EliminarPlantilla(CartaEliminarDTO obj) =>
            await Search<PR_tbCartas_CodigoResult>("app.PR_tbCartasPlantillas_Eliminar", new[] { Entero("@Cpl_Id", obj.Cpl_Id), Entero("@Usuario", obj.Usuario) });

        public async Task<Answer> Opciones(string tipo, int? padreId) =>
            await Read<PR_tbCartas_OpcionResult>("app.PR_tbCartas_Opciones",
                new[] { new SqlParameter() { ParameterName = "@Tipo", DbType = DbType.AnsiString, Value = tipo }, Entero("@Padre", padreId) });

        public async Task<Answer> Destinatarios(int? nivId, int? cunId, int? secId, int? estId, bool soloConSaldo, string? buscar, string? aluIds, bool incluirSaldo)
        {
            SqlParameter[] p =
            {
                Entero("@Niv_Id", nivId), Entero("@Cun_Id", cunId), Entero("@Sec_Id", secId), Entero("@Est_Id", estId),
                Bit("@SoloConSaldo", soloConSaldo), Texto("@Buscar", buscar), Texto("@Alu_Ids", aluIds), Bit("@IncluirSaldo", incluirSaldo)
            };
            return await Read<PR_tbCartas_DestinatarioResult>("app.PR_tbCartas_Destinatarios", p);
        }

        public async Task<Answer> Registrar(CartasRegistrarDTO obj, string cartasJson)
        {
            SqlParameter[] p =
            {
                new SqlParameter() { ParameterName = "@Cae_Lote", DbType = DbType.Guid, Value = obj.Cae_Lote },
                Entero("@Cpl_Id", obj.Cpl_Id),
                new SqlParameter() { ParameterName = "@Cartas", DbType = DbType.String, Value = cartasJson },
                Entero("@Usuario", obj.Usuario), Bit("@PuedeVerSaldo", obj.PuedeVerSaldo)
            };
            return await Search<PR_tbCartas_CodigoResult>("app.PR_tbCartasEmitidas_Registrar", p);
        }

        public async Task<Answer> Historial(int? aluId) =>
            await Read<PR_tbCartasEmitidas_ListResult>("app.PR_tbCartasEmitidas_List", new[] { Entero("@Alu_Id", aluId) });

        public async Task<Answer> Lote(Guid? lote, int? caeId, bool puedeVerSaldo)
        {
            SqlParameter[] p =
            {
                new SqlParameter() { ParameterName = "@Cae_Lote", DbType = DbType.Guid, Value = (object?)lote ?? DBNull.Value },
                Entero("@Cae_Id", caeId), Bit("@PuedeVerSaldo", puedeVerSaldo)
            };
            return await Read<PR_tbCartasEmitidas_LoteResult>("app.PR_tbCartasEmitidas_Lote", p);
        }
    }
}
