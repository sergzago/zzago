*&---------------------------------------------------------------------*
*& Include          ZBLOCKSALES_SSCR
*&---------------------------------------------------------------------*
selection-screen begin of block b1 with frame title text-001.
select-options: s_matnr for lv_matnr.
select-options: s_werks for lv_werks.
select-options: s_mmsta for lv_mmsta default '02'.
parameters: s_sel type abap_bool.
selection-screen end of block b1.
