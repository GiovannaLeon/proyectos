/*
PGA DEMO. Solo modifica RutaMVC, nunca Clave, NumOrden ni permisos.
1. Ejecutar sin cambiar los parámetros para revisar coincidencias.
2. Una vez copiados y compilados los archivos, @Aplicar=1 activa Roles.
3. @IncluirConsultas=1 añade los listados de solo lectura (no migran el alta).
No se cambia el menú de las pantallas cuyo flujo completo sigue pendiente.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Aplicar bit = 0;
DECLARE @IncluirConsultas bit = 0;

IF OBJECT_ID(N'dbo.Transaccion', N'U') IS NULL OR COL_LENGTH(N'dbo.Transaccion', N'RutaMVC') IS NULL
BEGIN
    RAISERROR(N'No se encuentra dbo.Transaccion.RutaMVC. Compruebe la base PGA.', 16, 1);
    RETURN;
END;

DECLARE @Mapa TABLE (
    ClaveOriginal nvarchar(300) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
    RutaMVC nvarchar(200) COLLATE DATABASE_DEFAULT NOT NULL,
    SoloConsulta bit NOT NULL
);
INSERT INTO @Mapa (ClaveOriginal, RutaMVC, SoloConsulta) VALUES
(N'mantenestructura/roles/roles.aspx', N'~/Estructura/Index/roles', 0),
(N'mantenestructura/sociedades/consultasociedades.aspx', N'~/Estructura/Index/sociedades', 1),
(N'mantenestructura/centrotramitacion/consultacentrotramitacion.aspx', N'~/Estructura/Index/centros', 1),
(N'mantenestructura/equipostrabajo/consultaequipostrabajo.aspx', N'~/Estructura/Index/equipos', 1),
(N'mantenestructura/usuarios/consultausuarios.aspx', N'~/Estructura/Index/usuarios', 1),
(N'mantenestructura/usuarios/consultausuariosportalweb.aspx', N'~/Estructura/Index/portal', 1),
(N'entidades/ciasseguros/ciasseguros.aspx', N'~/Estructura/Index/ciasseguros', 1),
(N'entidades/brokers/consultabroker.aspx', N'~/Estructura/Index/brokers', 1),
(N'entidades/colaboradores/consultacolaboradores.aspx', N'~/Estructura/Index/colaboradores', 1),
(N'entidades/reparadores/consultareparadores.aspx', N'~/Estructura/Index/reparadores', 1),
(N'entidades/proveedores/consultaproveedores.aspx', N'~/Estructura/Index/proveedores', 1),
(N'entidades/honorarioscolaboradores/consultahonorarioscolaboradores.aspx', N'~/Estructura/Index/honorarioscolaboradores', 1),
(N'entidades/honorariosreparadores/consultahonorariosreparadores.aspx', N'~/Estructura/Index/honorariosreparadores', 1),
(N'entidades/honorariosproveedores/consultahonorariosproveedores.aspx', N'~/Estructura/Index/honorariosproveedores', 1),
(N'entidades/marcas/consultamarcas.aspx', N'~/Estructura/Index/marcas', 1),
(N'entidades/serviciolunas/consultaserviciolunas.aspx', N'~/Estructura/Index/serviciolunas', 1),
(N'entidades/servicioneumaticos/consultaservicioneumaticos.aspx', N'~/Estructura/Index/servicioneumaticos', 1),
(N'entidades/servicioneumaticos/consultacontratosuministro.aspx', N'~/Estructura/Index/contratosuministro', 1);

BEGIN TRY
    IF @Aplicar = 1 BEGIN TRANSACTION;

    SELECT t.IdTransaccion, t.NumOrden, t.Denominacion, t.Clave,
           t.RutaMVC AS RutaAnterior, m.RutaMVC AS RutaNueva,
           m.ClaveOriginal, m.SoloConsulta
    INTO #Coincidencias
    FROM dbo.Transaccion AS t
    CROSS APPLY (
        SELECT LOWER(REPLACE(LTRIM(RTRIM(CONVERT(nvarchar(4000), t.Clave))), N'\', N'/')) COLLATE DATABASE_DEFAULT AS Ruta
    ) AS r
    INNER JOIN @Mapa AS m ON r.Ruta = m.ClaveOriginal
        OR RIGHT(r.Ruta, LEN(m.ClaveOriginal) + 1) = N'/' + m.ClaveOriginal
    WHERE (t.FechaBaja IS NULL OR t.FechaBaja > CONVERT(date, GETDATE()));

    SELECT m.ClaveOriginal, m.RutaMVC, m.SoloConsulta, COUNT(c.IdTransaccion) AS Coincidencias,
           CASE WHEN COUNT(c.IdTransaccion) = 1 THEN N'OK'
                WHEN COUNT(c.IdTransaccion) = 0 THEN N'NO ENCONTRADA'
                ELSE N'AMBIGUA' END AS Estado
    FROM @Mapa AS m
    LEFT JOIN #Coincidencias AS c ON c.ClaveOriginal = m.ClaveOriginal
    GROUP BY m.ClaveOriginal, m.RutaMVC, m.SoloConsulta
    ORDER BY m.SoloConsulta, m.ClaveOriginal;

    SELECT * FROM #Coincidencias ORDER BY SoloConsulta, NumOrden;

    IF @Aplicar = 1
    BEGIN
        IF EXISTS (
            SELECT m.ClaveOriginal
            FROM @Mapa AS m
            LEFT JOIN #Coincidencias AS c ON c.ClaveOriginal = m.ClaveOriginal
            WHERE m.SoloConsulta = 0 OR @IncluirConsultas = 1
            GROUP BY m.ClaveOriginal
            HAVING COUNT(c.IdTransaccion) <> 1
        )
        BEGIN
            RAISERROR(N'Hay claves ausentes o duplicadas; no se ha cambiado el menú. Revise las coincidencias.',16,1);
        END;

        IF EXISTS (
            SELECT IdTransaccion FROM #Coincidencias
            WHERE SoloConsulta = 0 OR @IncluirConsultas = 1
            GROUP BY IdTransaccion HAVING COUNT(*) > 1
        )
            RAISERROR(N'La misma transacción coincide con varias rutas; no se modifica.',16,1);

        UPDATE t
           SET RutaMVC = c.RutaNueva
        OUTPUT inserted.IdTransaccion, inserted.NumOrden, deleted.RutaMVC AS RutaAnterior, inserted.RutaMVC AS RutaNueva
        FROM dbo.Transaccion AS t
        INNER JOIN #Coincidencias AS c ON c.IdTransaccion = t.IdTransaccion
        WHERE (c.SoloConsulta = 0 OR @IncluirConsultas = 1)
          AND (t.FechaBaja IS NULL OR t.FechaBaja > CONVERT(date, GETDATE()))
          AND ISNULL(CONVERT(nvarchar(4000), t.Clave),N'') COLLATE DATABASE_DEFAULT = ISNULL(CONVERT(nvarchar(4000), c.Clave),N'') COLLATE DATABASE_DEFAULT
          AND ISNULL(CONVERT(nvarchar(4000), t.RutaMVC),N'') COLLATE DATABASE_DEFAULT <> c.RutaNueva COLLATE DATABASE_DEFAULT;

        COMMIT TRANSACTION;
    END;
    DROP TABLE #Coincidencias;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @Error nvarchar(2048);
    SET @Error = ERROR_MESSAGE();
    RAISERROR(N'%s',16,1,@Error);
END CATCH;
