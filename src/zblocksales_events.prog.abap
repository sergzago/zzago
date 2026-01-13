*&---------------------------------------------------------------------*
*& Include          ZBLOCKSALES_EVENTS
*&---------------------------------------------------------------------*
start-of-selection.
data(go_app) = new zcl_bls( ).
go_app->run(
  ir_matnr = s_matnr[]
  ir_werks = s_werks[]
  ir_mmsta = s_mmsta[]
  ir_sel = s_sel
  ).
