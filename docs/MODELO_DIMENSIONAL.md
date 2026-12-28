# Modelo dimensional

## Flujo

`DBCMAC -> extracción SSIS -> stg.IndicadorRecuperaciones -> etl.usp_CargarIndicadorRecuperaciones -> dimensiones/hecho -> bi.vw_IndicadorRecuperaciones -> Power BI`

## Dimensiones

| Dimensión | Clave de negocio | Uso |
|---|---|---|
| `dw.DimFecha` | fecha calendario | Snapshot y cierre comparativo |
| `dw.DimAgencia` | código de agencia | Agencia y región |
| `dw.DimAnalista` | código de persona | Responsable de la cartera |
| `dw.DimCartera` | código de cartera | Segmentación autorizada |

Las claves sustitutas permiten conservar el modelo aunque cambien los códigos o nombres del origen. El MVP hace actualización tipo 1 de atributos descriptivos. Si se requiere analizar reasignaciones históricas por vigencia, Analista y Cartera deberán pasar a SCD tipo 2.

## Tabla de hechos

`dw.FactRecuperacionSnapshot` conserva medidas aditivas:

- clientes y créditos;
- saldo de capital al cierre y actual;
- mora 8, 15, 30, 60, 90, 120 y total;
- saldo, saldo vigente y monto liberado de Mora Impacto;
- tipo de cambio utilizado.

Los ratios se calculan al consultar para evitar el error de sumar porcentajes.

## Reglas del origen detectadas

- Estados de producto considerados por la consulta existente: `2020, 2021, 2022, 2030, 2031, 2032, 2101, 2104, 2106, 2107, 2201, 2205`.
- Carta fianza se excluye mediante el código de producto `21`.
- Saldos en dólares se convierten con el tipo de cambio del día.
- Mora 60, 90 y 120 dependen de días de atraso estrictamente mayores al umbral.
- Créditos honrados descuentan el porcentaje de cobertura.

Estas reglas se documentan como hallazgos del SQL actual; requieren aprobación funcional antes de convertirse en contrato definitivo.

