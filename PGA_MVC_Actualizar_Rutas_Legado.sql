/* PGA MVC - rutas legadas compatibles con LegadoController.Index(id)
   Verificado contra MVC (4)(1).zip. Id de URL = NumOrden, NO IdTransaccion.
   PRECAUCION: la aplicacion requiere PGA_LegacyBaseUrl y sesion/permisos.
   Por defecto SIMULACION. Revisar resultados antes de poner @Aplicar=1.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Aplicar bit = 0;
IF OBJECT_ID(N'dbo.Transaccion',N'U') IS NULL OR COL_LENGTH(N'dbo.Transaccion',N'RutaMVC') IS NULL
    THROW 51000, 'No existe dbo.Transaccion.RutaMVC en esta base.', 1;
IF COL_LENGTH(N'dbo.Transaccion',N'NumOrden') IS NULL OR COL_LENGTH(N'dbo.Transaccion',N'Clave') IS NULL
    THROW 51001, 'Faltan NumOrden o Clave.', 1;

DECLARE @Objetivos TABLE (IdTransaccion int PRIMARY KEY, Grupo nvarchar(60));
INSERT INTO @Objetivos VALUES
(91,N'Proyectos'),(92,N'Proyectos'),(173,N'Proyectos'),(174,N'Proyectos'),
(139,N'Mantenimientos'),(168,N'Mantenimientos'),(169,N'Mantenimientos');

/* Añade otros registros de Proyectos, Reporting, Utilidades e Incidencias
   únicamente cuando Clave sea una ruta .aspx aceptada por LegadoController.
   No reemplaza las rutas MVC que ya estén configuradas. */
;WITH Candidatos AS (
 SELECT t.IdTransaccion,t.NumOrden,t.Denominacion,t.Clave,t.RutaMVC,
        REPLACE(LTRIM(RTRIM(CONVERT(nvarchar(1000),t.Clave))),N'\',N'/') AS ClaveNormal,
        CASE WHEN o.IdTransaccion IS NOT NULL THEN o.Grupo ELSE N'Otros legados' END AS Grupo
 FROM dbo.Transaccion t LEFT JOIN @Objetivos o ON o.IdTransaccion=t.IdTransaccion
 WHERE o.IdTransaccion IS NOT NULL OR (
       (t.RutaMVC IS NULL OR LTRIM(RTRIM(t.RutaMVC))=N'')
       AND (LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'proyectos/%'
         OR LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'mantengenerales/%'
         OR LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'mantenestructura/%'
         OR LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'mantenautorizacion/%'
         OR LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'clientes/%'
         OR LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'entidades/%'
         OR LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'adm/%'
         OR LOWER(CONVERT(nvarchar(1000),t.Clave)) LIKE N'agenda/%'))
), Elegibles AS (
 SELECT *,N'/Legado/Index/' + CONVERT(nvarchar(20),NumOrden) AS RutaNueva
 FROM Candidatos
 WHERE NumOrden IS NOT NULL
   AND ClaveNormal NOT LIKE N'%..%'
   AND ClaveNormal NOT LIKE N'%://%'
   AND ClaveNormal NOT LIKE N'%#%'
   AND ClaveNormal NOT LIKE N'%;%'
   AND (ClaveNormal LIKE N'proyectos/%.aspx%'
     OR ClaveNormal LIKE N'mantengenerales/%.aspx%'
     OR ClaveNormal LIKE N'mantenestructura/%.aspx%'
     OR ClaveNormal LIKE N'mantenautorizacion/%.aspx%'
     OR ClaveNormal LIKE N'clientes/%.aspx%'
     OR ClaveNormal LIKE N'entidades/%.aspx%'
     OR ClaveNormal LIKE N'adm/%.aspx%'
     OR ClaveNormal LIKE N'agenda/%.aspx%')
   AND (RutaMVC IS NULL OR LTRIM(RTRIM(RutaMVC))=N'')
   AND NOT EXISTS (SELECT 1 FROM dbo.Transaccion x WHERE x.NumOrden=Candidatos.NumOrden AND x.IdTransaccion<>Candidatos.IdTransaccion)
)
SELECT IdTransaccion,NumOrden,Denominacion,Clave,RutaMVC AS RutaAnterior,RutaNueva,Grupo
INTO #RutasPendientes FROM Elegibles;

SELECT DB_NAME() AS BaseDatos,@@SERVERNAME AS Servidor,@Aplicar AS Aplicar;
SELECT * FROM #RutasPendientes ORDER BY Grupo,NumOrden;
SELECT t.IdTransaccion,t.NumOrden,t.Denominacion,t.Clave,t.RutaMVC,
       CASE WHEN p.IdTransaccion IS NOT NULL THEN N'LISTO'
            WHEN NULLIF(LTRIM(RTRIM(t.RutaMVC)),N'') IS NOT NULL THEN N'YA CONFIGURADA'
            ELSE N'REVISAR CLAVE O NUMORDEN' END AS Estado
FROM dbo.Transaccion t LEFT JOIN #RutasPendientes p ON p.IdTransaccion=t.IdTransaccion
WHERE t.IdTransaccion IN (91,92,173,174,139,168,169)
ORDER BY t.IdTransaccion;

IF @Aplicar=1
BEGIN
 BEGIN TRY
  BEGIN TRANSACTION;
  UPDATE t SET RutaMVC=p.RutaNueva
  OUTPUT inserted.IdTransaccion,deleted.RutaMVC AS RutaAnterior,inserted.RutaMVC AS RutaNueva
  FROM dbo.Transaccion t JOIN #RutasPendientes p ON p.IdTransaccion=t.IdTransaccion
  WHERE (t.RutaMVC IS NULL OR LTRIM(RTRIM(t.RutaMVC))=N'')
    AND t.NumOrden=p.NumOrden AND t.Clave=p.Clave;
  SELECT @@ROWCOUNT AS RegistrosActualizados;
  COMMIT TRANSACTION;
 END TRY
 BEGIN CATCH
  IF @@TRANCOUNT>0 ROLLBACK TRANSACTION;
  THROW;
 END CATCH
END
ELSE SELECT N'SIMULACION: cambia @Aplicar a 1 solo tras revisar rutas y entorno.' AS Resultado;
DROP TABLE #RutasPendientes;
