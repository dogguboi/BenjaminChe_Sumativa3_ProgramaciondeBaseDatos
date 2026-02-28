-- =============================================================
--  ACTIVIDAD SUMATIVA 3 Semana 8 - Benjamin Che
-- =============================================================

SET SERVEROUTPUT ON

-- ==============================================================
--  CASO 1: TRIGGER tr_actualizar_total_consumos
-- ==============================================================

CREATE OR REPLACE TRIGGER tr_actualizar_total_consumos
AFTER INSERT OR UPDATE OR DELETE ON consumo
FOR EACH ROW
DECLARE
BEGIN
    IF INSERTING THEN
        UPDATE total_consumos
           SET monto_consumos = monto_consumos + :NEW.monto
         WHERE id_huesped = :NEW.id_huesped;
        IF SQL%ROWCOUNT = 0 THEN
            INSERT INTO total_consumos (id_huesped, monto_consumos)
            VALUES (:NEW.id_huesped, :NEW.monto);
        END IF;

    ELSIF UPDATING THEN
        UPDATE total_consumos
           SET monto_consumos = monto_consumos + (:NEW.monto - :OLD.monto)
         WHERE id_huesped = :NEW.id_huesped;

    ELSIF DELETING THEN
        UPDATE total_consumos
           SET monto_consumos = monto_consumos - :OLD.monto
         WHERE id_huesped = :OLD.id_huesped;
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Error en trigger tr_actualizar_total_consumos: ' || SQLERRM);
END;
/


-- ==============================================================
--  CASO 1: Bloque anonimo
-- ==============================================================

DECLARE
    v_max_id consumo.id_consumo%TYPE;
BEGIN
    -- 1. Obtiene el ID maximo actual para generar el siguiente
    SELECT MAX(id_consumo) INTO v_max_id FROM consumo;

    -- 1. Insercion de nuevo consumo para el huesped 340006, reserva 1587, monto US$150
    INSERT INTO consumo (id_consumo, id_reserva, id_huesped, monto)
    VALUES (v_max_id + 1, 1587, 340006, 150);

    DBMS_OUTPUT.PUT_LINE('Consumo insertado con ID: ' || (v_max_id + 1)
        || ' | Huésped: 340006 | Monto: 150');

    -- 2. Eliminacion del consumo con ID 11473
    DELETE FROM consumo WHERE id_consumo = 11473;
    DBMS_OUTPUT.PUT_LINE('Consumo eliminado ID: 11473');

    -- 3. Actualizacion del consumo con ID 10688 a US$95
    UPDATE consumo SET monto = 95 WHERE id_consumo = 10688;
    DBMS_OUTPUT.PUT_LINE('Consumo actualizado ID: 10688 -> monto: 95');

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('--- Prueba finalizada correctamente ---');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Error en bloque de prueba: ' || SQLERRM);
END;
/

-- Verificacion de resultados Caso 1
SELECT * FROM total_consumos WHERE id_huesped IN (340006, 340056, 340131)
ORDER BY id_huesped;

SELECT id_consumo, id_reserva, id_huesped, monto
FROM consumo
WHERE id_huesped IN (340006, 340056, 340131)
   OR id_consumo IN (10688)
ORDER BY id_huesped, id_consumo;


-- ==============================================================
--  CASO 2: Paquete pkg_hotel
-- ==============================================================

CREATE OR REPLACE PACKAGE pkg_hotel AS
    -- Variable publica para almacenar el monto de tours del huesped actual
    g_monto_tours NUMBER := 0;

    -- Funcion que retorna el total en dolares que debe pagar el huesped por tours
    FUNCTION fn_tours(p_id_huesped IN huesped.id_huesped%TYPE)
        RETURN NUMBER;
END pkg_hotel;
/

CREATE OR REPLACE PACKAGE BODY pkg_hotel AS

    FUNCTION fn_tours(p_id_huesped IN huesped.id_huesped%TYPE)
        RETURN NUMBER
    IS
        v_monto NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(t.valor_tour * ht.num_personas), 0)
          INTO v_monto
          FROM huesped_tour ht
          JOIN tour t ON ht.id_tour = t.id_tour
         WHERE ht.id_huesped = p_id_huesped;

        -- Almacena el resultado en la variable publica del paquete
        g_monto_tours := v_monto;
        RETURN v_monto;

    EXCEPTION
        WHEN OTHERS THEN
            g_monto_tours := 0;
            RETURN 0;
    END fn_tours;

END pkg_hotel;
/


-- ==============================================================
--  CASO 2: Funcion fn_obtener_agencia
-- ==============================================================

CREATE OR REPLACE FUNCTION fn_obtener_agencia(
    p_id_huesped IN huesped.id_huesped%TYPE
) RETURN VARCHAR2
IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_nom_agencia agencia.nom_agencia%TYPE;
    v_msg_error   reg_errores.msg_error%TYPE;
    v_id_error    NUMBER;
BEGIN
    SELECT a.nom_agencia
      INTO v_nom_agencia
      FROM agencia a
      JOIN huesped h ON a.id_agencia = h.id_agencia
     WHERE h.id_huesped = p_id_huesped;

    COMMIT;
    RETURN v_nom_agencia;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        v_msg_error := 'ORA-01403: no se han encontrado datos. ID_HUESPED: ' || TO_CHAR(p_id_huesped);
        SELECT sq_error.NEXTVAL INTO v_id_error FROM DUAL;
        INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
        VALUES (v_id_error, 'fn_obtener_agencia', v_msg_error);
        COMMIT;
        RETURN 'NO REGISTRA AGENCIA';

    WHEN OTHERS THEN
        v_msg_error := SQLERRM || '. ID_HUESPED: ' || TO_CHAR(p_id_huesped);
        SELECT sq_error.NEXTVAL INTO v_id_error FROM DUAL;
        INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
        VALUES (v_id_error, 'fn_obtener_agencia', v_msg_error);
        COMMIT;
        RETURN 'NO REGISTRA AGENCIA';
END fn_obtener_agencia;
/


-- ==============================================================
--  CASO 2: Funcion fn_obtener_consumos
-- ==============================================================

CREATE OR REPLACE FUNCTION fn_obtener_consumos(
    p_id_huesped IN huesped.id_huesped%TYPE
) RETURN NUMBER
IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_monto     NUMBER := 0;
    v_msg_error reg_errores.msg_error%TYPE;
    v_id_error  NUMBER;
BEGIN
    SELECT monto_consumos
      INTO v_monto
      FROM total_consumos
     WHERE id_huesped = p_id_huesped;

    COMMIT;
    RETURN NVL(v_monto, 0);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        v_msg_error := 'ORA-01403: no se han encontrado datos. ID_HUESPED: ' || TO_CHAR(p_id_huesped);
        SELECT sq_error.NEXTVAL INTO v_id_error FROM DUAL;
        INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
        VALUES (v_id_error, 'fn_obtener_consumos', v_msg_error);
        COMMIT;
        RETURN 0;

    WHEN OTHERS THEN
        v_msg_error := SQLERRM || '. ID_HUESPED: ' || TO_CHAR(p_id_huesped);
        SELECT sq_error.NEXTVAL INTO v_id_error FROM DUAL;
        INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
        VALUES (v_id_error, 'fn_obtener_consumos', v_msg_error);
        COMMIT;
        RETURN 0;
END fn_obtener_consumos;
/


-- ==============================================================
--  CASO 2: Funcion AUXILIAR fn_descuento_consumos
-- ==============================================================

CREATE OR REPLACE FUNCTION fn_descuento_consumos(
    p_monto_consumos IN NUMBER
) RETURN NUMBER
IS
    v_pct NUMBER := 0;
BEGIN
    SELECT pct
      INTO v_pct
      FROM tramos_consumos
     WHERE p_monto_consumos BETWEEN vmin_tramo AND vmax_tramo;

    RETURN NVL(v_pct, 0);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 0;
    WHEN OTHERS THEN
        RETURN 0;
END fn_descuento_consumos;
/


-- ==============================================================
--  CASO 2: PROCEDIMIENTO PRINCIPAL prc_cobro_diario
-- ==============================================================

CREATE OR REPLACE PROCEDURE prc_cobro_diario(
    p_fecha       IN DATE   := TO_DATE('18/08/2021', 'DD/MM/YYYY'),
    p_tipo_cambio IN NUMBER := 915
)
IS
    -- Variables de trabajo
    v_id_huesped       huesped.id_huesped%TYPE;
    v_nombre           detalle_diario_huespedes.nombre%TYPE;
    v_nom_agencia      detalle_diario_huespedes.agencia%TYPE;
    v_id_agencia       huesped.id_agencia%TYPE;
    v_count            NUMBER := 0;

    -- Montos en dolares (para cálculos)
    v_aloj_dolar       NUMBER;
    v_consumos_dolar   NUMBER;
    v_tours_dolar      NUMBER;
    v_personas         NUMBER;
    v_pct_dcto         NUMBER;

    -- Montos convertidos a pesos chilenos
    v_alojamiento      detalle_diario_huespedes.alojamiento%TYPE;
    v_consumos         detalle_diario_huespedes.consumos%TYPE;
    v_tours            detalle_diario_huespedes.tours%TYPE;
    v_subtotal         detalle_diario_huespedes.subtotal_pago%TYPE;
    v_dcto_consumos    detalle_diario_huespedes.descuento_consumos%TYPE;
    v_dcto_agencia     detalle_diario_huespedes.descuentos_agencia%TYPE;
    v_total            detalle_diario_huespedes.total%TYPE;

    -- Cursor: huespedes con salida = p_fecha (ingreso + estadia = p_fecha)
    -- r.estadia NO va en GROUP BY: se suma dentro de SUM para soportar
    -- múltiples reservas del mismo huésped con distinta estadía.
    CURSOR cur_huespedes IS
        SELECT h.id_huesped,
               h.nom_huesped || ' ' || h.appat_huesped || ' ' || h.apmat_huesped AS nombre,
               h.id_agencia,
               SUM((hab.valor_habitacion + hab.valor_minibar) * r.estadia) AS aloj_dolar
          FROM huesped h
          JOIN reserva r          ON h.id_huesped = r.id_huesped
          JOIN detalle_reserva dr  ON r.id_reserva = dr.id_reserva
          JOIN habitacion hab      ON dr.id_habitacion = hab.id_habitacion
         WHERE TRUNC(r.ingreso + r.estadia) = TRUNC(p_fecha)
         GROUP BY h.id_huesped,
                  h.nom_huesped || ' ' || h.appat_huesped || ' ' || h.apmat_huesped,
                  h.id_agencia;

BEGIN
    -- ---------------------------------------------------------
    -- Limpieza de tablas antes del proceso
    -- ---------------------------------------------------------
    DELETE FROM detalle_diario_huespedes;
    DELETE FROM reg_errores;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Tablas limpiadas. Procesando fecha: '
        || TO_CHAR(p_fecha, 'DD/MM/YYYY'));

    -- ---------------------------------------------------------
    -- Procesamiento por huesped
    -- ---------------------------------------------------------
    FOR rec IN cur_huespedes LOOP

        v_id_huesped  := rec.id_huesped;
        v_nombre      := rec.nombre;
        v_id_agencia  := rec.id_agencia;
        v_aloj_dolar  := rec.aloj_dolar;

        DBMS_OUTPUT.PUT_LINE('>> Procesando huesped: ' || v_id_huesped || ' - ' || v_nombre);

        -- 1. Agencia (funcion con manejo de errores propio)
        v_nom_agencia := fn_obtener_agencia(v_id_huesped);

        -- 2. Consumos en dolares desde TOTAL_CONSUMOS
        v_consumos_dolar := fn_obtener_consumos(v_id_huesped);

        -- 3. Tours en dolares desde el package
        v_tours_dolar := pkg_hotel.fn_tours(v_id_huesped);

        -- 4. Personas registradas en huesped_tour
        BEGIN
            SELECT NVL(SUM(ht.num_personas), 0)
              INTO v_personas
              FROM huesped_tour ht
             WHERE ht.id_huesped = v_id_huesped;
        EXCEPTION
            WHEN OTHERS THEN v_personas := 0;
        END;

        -- 5. Conversion a pesos (redondeado a entero)
        v_alojamiento := ROUND(v_aloj_dolar      * p_tipo_cambio);
        v_consumos    := ROUND(v_consumos_dolar   * p_tipo_cambio);
        v_tours       := ROUND(v_tours_dolar      * p_tipo_cambio) + (v_personas * 35000);

        -- 6. Subtotal acumulado
        v_subtotal := v_alojamiento + v_consumos + v_tours;

        -- 7. Descuento por tramo de consumo (sobre monto consumos en pesos)
        v_pct_dcto      := fn_descuento_consumos(v_consumos_dolar);
        v_dcto_consumos := ROUND(v_consumos * v_pct_dcto);

        -- 8. Descuento agencia: solo VIAJES ALBERTI → 12% sobre subtotal
        IF v_nom_agencia = 'VIAJES ALBERTI' THEN
            v_dcto_agencia := ROUND(v_subtotal * 0.12);
        ELSE
            v_dcto_agencia := 0;
        END IF;

        -- 9. Total final
        v_total := v_subtotal - v_dcto_consumos - v_dcto_agencia;

        -- 10. Inserción en tabla resultado
        INSERT INTO detalle_diario_huespedes (
            id_huesped, nombre, agencia,
            alojamiento, consumos, tours,
            subtotal_pago, descuento_consumos, descuentos_agencia, total
        ) VALUES (
            v_id_huesped, v_nombre, v_nom_agencia,
            v_alojamiento, v_consumos, v_tours,
            v_subtotal, v_dcto_consumos, v_dcto_agencia, v_total
        );

        v_count := v_count + 1;
        DBMS_OUTPUT.PUT_LINE('   OK | Agencia: ' || v_nom_agencia
            || ' | Total CLP: $' || TO_CHAR(v_total, '999,999,999'));

    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('=== Proceso finalizado. ' || v_count || ' registros insertados ===');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR en prc_cobro_diario: ' || SQLERRM);
        RAISE;
END prc_cobro_diario;
/


-- ==============================================================
--  EJECUCION DEL PROCEDIMIENTO PRINCIPAL
--  Fecha de corte : 18/08/2021
--  Tipo de cambio : $915 pesos por dólar
-- ==============================================================

BEGIN
    prc_cobro_diario(
        p_fecha       => TO_DATE('18/08/2021', 'DD/MM/YYYY'),
        p_tipo_cambio => 915
    );
END;
/


-- ==============================================================
--  CONSULTAS DE VERIFICACION
-- ==============================================================

-- Resultado tabla DETALLE_DIARIO_HUESPEDES
SELECT id_huesped,
       nombre,
       agencia,
       TO_CHAR(alojamiento,    '999,999,999') AS alojamiento,
       TO_CHAR(consumos,       '999,999,999') AS consumos,
       TO_CHAR(tours,          '999,999,999') AS tours,
       TO_CHAR(subtotal_pago,  '999,999,999') AS subtotal_pago,
       TO_CHAR(descuento_consumos,  '999,999,999') AS dcto_consumos,
       TO_CHAR(descuentos_agencia,  '999,999,999') AS dcto_agencia,
       TO_CHAR(total,          '999,999,999') AS total
FROM detalle_diario_huespedes
ORDER BY id_huesped;

-- Registro de errores
SELECT * FROM reg_errores ORDER BY id_error;