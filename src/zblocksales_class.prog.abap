*&---------------------------------------------------------------------*
*& Include          ZBLOCKSALES_CLASS
*&---------------------------------------------------------------------*
*&---------------------------------------------------------------------*
*& Class ZCL_BLS
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
CLASS ZCL_BLS DEFINITION FINAL.
  PUBLIC SECTION.
    TYPES:
      tr_matnr TYPE RANGE OF matnr, " тип для выбранных материалов
      tr_werks TYPE RANGE OF werks_d, " тип для выбранных заводов
      tr_mmsta TYPE RANGE OF mmsta. " статус материала для завода

  METHODS:
    run         "определение метода run - запуск класса. В качестве входных параметров - данные с селекционного экрана
      IMPORTING
        ir_matnr TYPE tr_matnr
        ir_werks TYPE tr_werks
        ir_mmsta TYPE tr_mmsta
        ir_sel type abap_bool,
    on_user_command FOR EVENT added_function OF cl_salv_events  " пользовательские команды
      IMPORTING
        e_salv_function.
  PRIVATE SECTION.
    types: begin of ty_blkmatnr,  " Определяем структуру для вывода данных в alv-таблице
          matnr type matnr,
          maktx type maktx,
          mtart type mtart,
          werks type werks_d,
          mmsta type mmsta,
      end of ty_blkmatnr.

    data:
      mr_matnr type tr_matnr,
      mr_werks type tr_werks,
      lt_matnr type table of ty_blkmatnr,
      mo_container type ref to cl_gui_docking_container,
      lo_alv type ref to cl_salv_table,
      lo_functions type ref to cl_salv_functions_list,
      lo_sorts type ref to cl_salv_sorts,
      lo_sort type ref to cl_salv_sort.

    methods:
      _get_main_data,
      _init_alv,
      _setup_alv
        importing io_alv type ref to cl_salv_table,
      _clear_status,
      _refresh_alv.
ENDCLASS.
*&---------------------------------------------------------------------*
*& Class (Implementation) ZCL_BLS
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
CLASS ZCL_BLS IMPLEMENTATION.
  METHOD run.
    _get_main_data( ).
    _init_alv( ).
    call screen 0100.
  ENDMETHOD.

  METHOD on_user_command.
    case e_salv_function.
      when 'CLEARSTATUS'.
        _clear_status( ).
    endcase.
  ENDMETHOD.

  METHOD _get_main_data.
    select marc~matnr,
           makt~maktx,
           mara~mtart,
           marc~werks,
           marc~mmsta
      into table @lt_matnr
      from marc
        join mara on mara~matnr eq marc~matnr
        join makt on makt~matnr eq marc~matnr and makt~spras eq 'R'
      where marc~matnr in @s_matnr and marc~werks in @s_werks and marc~mmsta in @s_mmsta and marc~mmsta ne ''.
    if s_sel eq abap_true.
      select mara~matnr,
           makt~maktx,
           mara~mtart,
           '    ' as werks,
           mara~mstae as mmsta
        into table @data(lt_matnr_all)
        from mara
          join makt on makt~matnr eq mara~matnr and makt~spras eq 'R'
        where mara~matnr in @s_matnr and mara~mstae in @s_mmsta and mara~mstae ne ''.
        append lines of lt_matnr_all to lt_matnr.
    endif.
    sort lt_matnr by matnr werks mmsta.
  ENDMETHOD.

  METHOD _init_alv.
    mo_container = NEW #(
      repid = sy-repid
      dynnr = '0100'
      extension = 10000
    ).
    try.
      cl_salv_table=>factory(
        exporting
          r_container = mo_container
        importing
          r_salv_table = lo_alv
        changing
          t_table = lt_matnr ).
    catch cx_salv_msg into data(lx_salv_msg).
      message lx_salv_msg->get_text( ) type 'E'.
    endtry.
    _setup_alv( exporting io_alv = lo_alv ).
    lo_alv->display( ).
  ENDMETHOD.

  METHOD _setup_alv.
    data: lv_icon type string,
          lo_functions type ref to cl_salv_functions_list,
          lo_selections type ref to cl_salv_selections.


*   Включаем все функции alv-представления
       lo_functions = io_alv->get_functions( ).
       lo_functions->set_all( ).
*   Разрешаем мультивыбор
       lo_selections = io_alv->get_selections( ).
       lo_selections->set_selection_mode( if_salv_c_selection_mode=>multiple ).
*   Сортируем по коду материала
       lo_sorts = io_alv->get_sorts( ).
       lo_sort = lo_sorts->add_sort(
          columnname = 'MATNR'
          position = 1
          sequence = if_salv_c_sort=>sort_up ).
       lo_sort = lo_sorts->add_sort(
          columnname = 'MAKTX'
          position = 2
          sequence = if_salv_c_sort=>sort_up ).
       lo_sort = lo_sorts->add_sort(
          columnname = 'MTART'
          position = 3
          sequence = if_salv_c_sort=>sort_up ).
       try.
         clear lv_icon.
         call method lo_functions->add_function
          exporting
            name = 'CLEARSTATUS'
            icon = lv_icon
            text = |{ 'Очистить статус'(t01) }|
            tooltip = |{ 'Очистить статус'(t01) }|
            position = 2.
       catch cx_salv_msg cx_salv_existing cx_salv_wrong_call.
       endtry.
       data(lo_events) = io_alv->get_event( ).
       set handler on_user_command for lo_events.
  ENDMETHOD.
 METHOD _clear_status.
   data: lt_selected_rows type salv_t_row,
         lo_selection type ref to cl_salv_selections,
         lv_answer type c length 1,
         ls_mara type mara,
         ls_marc type marc,
         lv_str(2048) type c.
   data: lv_log_object    type balobj_d value 'ZMATSTATUS',
         lv_log_subobject type balsubobj value 'ZMATSTATUS',
         lv_log_handle    type balloghndl.
   data:
         lv_date_char TYPE char10,  " Дата в формате YYYYMMDD
         lv_time_char TYPE char8,   " Время в формате hhmmss
         lv_timestamp TYPE char14.  " Итоговый штамп YYYYMMDDhhmmss

   call function 'POPUP_TO_CONFIRM'
    exporting
      titlebar              = 'Подтверждение'
      text_question         = 'Вы уверены, что хотите очистить статус?'
      display_cancel_button = ''
    importing
      answer                = lv_answer.
   case lv_answer.
     when '1'.
"       message 'Clear status' type 'I'.

      " Получаем текущую дату и время
       lv_date_char = sy-datum.  " Уже в формате YYYYMMDD
       lv_time_char = sy-uzeit.  " Уже в формате hhmmss

      " Объединяем в timestamp
       lv_timestamp = lv_date_char && lv_time_char.  " -> '20240512153045' (пример)
      " Создаем объект логирования (SLG1)
       call function 'BAL_LOG_CREATE'
        exporting
          i_s_log     = VALUE bal_s_log(
            object    = lv_log_object
            subobject = lv_log_subobject
            extnumber = lv_timestamp
            aluser    = sy-uname
            altime    = sy-uzeit
            aldate    = sy-datum
          )
         importing
           e_log_handle = lv_log_handle.
       lo_selection = lo_alv->get_selections( ).
       lt_selected_rows = lo_selection->get_selected_rows( ).
       loop at lt_selected_rows into data(lv_row).
         read table lt_matnr index lv_row into data(ls_selected_data).
         if sy-subrc = 0.
           if ls_selected_data-werks eq '    '.  " очищаем общий статус - табл. mara
             select single * from mara into ls_mara
               where matnr eq ls_selected_data-matnr.
             if sy-subrc = 0.
               ls_mara-mstae = ''.
               update mara from ls_mara.
               clear lv_str.
               lv_str = |Очищен общий статус материала { ls_selected_data-matnr }|.
               call function 'BAL_LOG_MSG_ADD_FREE_TEXT'
                exporting
                  i_log_handle  = lv_log_handle
                  i_msgty       = 'I'
                  i_text        = lv_str.
             endif.
           else.
             select single * from marc into ls_marc
               where matnr eq ls_selected_data-matnr
                 and werks eq ls_selected_data-werks.
             if sy-subrc = 0.
               ls_marc-mmsta = ''.
               update marc from ls_marc.
               clear lv_str.
               lv_str = | Очищен статус материала { ls_selected_data-matnr } по заводу { ls_selected_data-werks }|.
               call function 'BAL_LOG_MSG_ADD_FREE_TEXT'
                exporting
                  i_log_handle  = lv_log_handle
                  i_msgty       = 'I'
                  i_text        = lv_str.
             endif.
           endif.
         endif.
       endloop.
       call function 'BAL_DB_SAVE'
        exporting
          i_client        = sy-mandt
          i_save_all      = 'X'
          i_t_log_handle  = VALUE bal_t_logh( ( lv_log_handle ) ).
       _refresh_alv( ).
     when '2'.
"       message 'Продлжить' type 'I'.
   endcase.
 ENDMETHOD.

  METHOD _refresh_alv.
      data: ls_stable type lvc_s_stbl.

    ls_stable-row = abap_true.
    ls_stable-col = abap_true.

    _get_main_data( ).
    call method lo_alv->refresh
      exporting
        s_stable = ls_stable.
ENDMETHOD.
ENDCLASS.
