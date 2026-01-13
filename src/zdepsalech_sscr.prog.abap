*&---------------------------------------------------------------------*
*& Include          ZDEPSALECH_SSCR
*&---------------------------------------------------------------------*
types: begin of ts_material,
        matnr type matnr,
        maktx type maktx,
        meins type meins,
        zzsetcode type zdt_setcode,
        zzdepsale type zdt_depsale,
      end of ts_material,
      begin of ty_prices,
        knumh type knumh,
        kschl type kscha,
        werks type werks_d,
        matnr type matnr,
        vrkme type vrkme,
        datbi type kodatbi,
        datab type kodatab,
        kbetr type kbetr_kond,
        akart type akart,
        ctype type RDM_CUSTOMER_TYPE,
       end of ty_prices.

data: "lv_mat type string,
      ls_mara type ts_material,
      ls_cmara type mara,
      lt_a071vk type table of ty_prices,
      lo_proxy type ref to zco_si_ch_sale_dep_async_out,
      ls_out type zmt_ch_sale_dlep.

DATA:
      lv_timestamp_utc TYPE timestamp,       " Таймстамп в UTC
      lv_timestamp_utc_l type timestamp,
      lv_datbi type kodatbi,
      lv_numberprice type i,
      lv_index type i,
      lv_name type string,
      lv_id type string,
      lv_price type string.

field-symbols:  <ls_price> type zdt_ch_sale_dep_price_entr_tab.

SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE TEXT-001.
PARAMETERS: p_matnr TYPE matnr VISIBLE LENGTH 10.
SELECTION-SCREEN END OF BLOCK b1.

* Дополнительный блок (изначально скрыт)
SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE TEXT-002.
SELECTION-SCREEN COMMENT /1(70) lv_mat modif id bl2.
SELECTION-SCREEN COMMENT /1(70) lv_zzdep modif id bl2.
PARAMETERS: p_zzdeps TYPE ZDT_DEPSALE as listbox VISIBLE LENGTH 10 modif id bl2.
SELECTION-SCREEN COMMENT /1(70) lv_empt modif id bl3.
selection-screen pushbutton /5(15) but_ex user-command execute modif id bl3.
selection-screen pushbutton 30(15) but_cn user-command cancel modif id bl3.
SELECTION-SCREEN END OF BLOCK b2.


* Переменные для контроля видимости
DATA: lv_show_block2 TYPE abap_bool VALUE abap_false,
      lv_show_block3 type abap_bool value abap_false.

INITIALIZATION.
  but_ex = 'Отправить'(003).
  but_cn = 'Отменить'(004).
  perform fill_depsale.

form fill_depsale.
  data lt_values type vrm_values.
  select depsale,depname from ZTDEPARTSALET where langu eq 'R' into table @data(lt_depsale).
  loop at lt_depsale into data(ls_depsale).
      append value #( key = ls_depsale-depsale text = ls_depsale-depname ) to lt_values.
  endloop.
  call function 'VRM_SET_VALUES'
    exporting
      id = 'p_zzdeps'
      values = lt_values.
endform.
* Обработка ввода p_matnr
AT SELECTION-SCREEN ON p_matnr.
  IF p_matnr IS NOT INITIAL.
    lv_show_block2 = abap_true. " Показать блок после ввода
  ELSE.
    lv_show_block2 = abap_false. " Скрыть, если поле очищено
  ENDIF.

at selection-screen on p_zzdeps.
  if p_zzdeps is not initial.
    lv_show_block3 = abap_true.
  else.
    lv_show_block3 = abap_false.
  endif.

* Динамическое управление экраном
AT SELECTION-SCREEN OUTPUT.
    LOOP AT SCREEN.
    IF screen-group1 = 'BL2'. " Группа для элементов блока b2
      IF lv_show_block2 = abap_true.
        screen-active = 1. " Показать
        select single mara~matnr,
                      makt~maktx,
                      mara~meins,
                      mara~zzsetcode,
                      mara~zzdepsale
             from mara
             join makt on makt~matnr EQ mara~matnr and makt~spras EQ 'R'
             into @ls_mara
             where mara~matnr EQ @p_matnr.
          shift ls_mara-zzsetcode left deleting leading '0'.
          lv_mat = |{ ls_mara-matnr } { ls_mara-maktx }|.
          shift lv_mat left deleting leading '0'.
          select single depname
            from ZTDEPARTSALET
            into @data(lv_depname)
            where depsale eq @ls_mara-zzdepsale and langu eq 'R'.
          lv_zzdep = |Отдел продаж { ls_mara-zzdepsale } - { lv_depname }|.
          shift ls_mara-zzdepsale left deleting leading '0'.
          case ls_mara-meins.
            when 'KG'.
              lv_name = 'КГ'.
              lv_id = 'KGM'.
            when 'ST'.
              lv_name = 'ШТ'.
              lv_id = 'PCE'.
            when 'G'.
              lv_name = 'Г'.
              lv_id = 'HGM'.
           endcase.
      ELSE.
        screen-active = 0. " Скрыть
      ENDIF.
      MODIFY SCREEN.
    ENDIF.
    if screen-group1 = 'BL3'.
      if lv_show_block3 = abap_true.
        screen-active = 1.
      else.
        screen-active = 0.
      endif.
      modify screen.
    endif.
  ENDLOOP.

  at selection-screen.
    case sy-ucomm.
      when 'ONLI'.
        if p_matnr is initial.
            message | Введите код материала и нажмите Enter | type 'I'.
        else.
          if p_matnr is not initial and lv_show_block2 = abap_false.
               message | После ввода кода материала нажмите Enter | type 'I'.
          else.
            if p_zzdeps is initial.
                 message | Введите номер нового отдела и нажмите Enter | type 'I'.
             else.
                  if p_zzdeps is not initial.
                    message | Нажмите кнопку "Отправить" | type 'I'.
                  endif.
             endif.
          endif.
        endif.
      when 'EXECUTE'.
       data(new_zzdeps) = substring( val = p_zzdeps off = 0 len = 2 ).
       data(n_zzdeps) = new_zzdeps.
       shift new_zzdeps left deleting leading '0'.
       if ls_mara-zzdepsale = new_zzdeps.
          message |Номер нового отдела должен отличаться от номера старого!| type 'E'.
       else.
" Получение действующих ценовых условий для всех заводов
        select
           a~knumh,
           a~kschl,
           a~werks,
           a~matnr,
           a~vrkme,
           a~datbi,
           a~datab,
           kp~kbetr,
           w~akart,
           w~customer_type
        into table @lt_a071vk
        from a071 as a
          inner join konp as kp on kp~knumh = a~knumh and kp~kschl = a~kschl
          left join wakh as w on w~aktnr = kp~aktnr
        where a~kappl = 'V'
          AND a~kschl IN ('VKP0','VKA0')
          AND a~vkorg = 'RU01'
          AND a~vtweg = '01'
          AND a~matnr = @ls_mara-matnr
          AND a~datab LE @sy-datum
          AND a~datbi GE @sy-datum.
        if sy-subrc = 0.
" Удаляем все цены старого отдела во всех магазинах
          clear ls_out.
          insert value #( shop_indices = ''
                          namegood = ls_mara-maktx
                          price_entry = value zdt_ch_sale_dep_price_entr_tab( )
                          measure_type = value zdt_ch_sale_dep_measure_type( )
                          marking_of_the_good = ls_mara-zzsetcode )
             into table ls_out-mt_ch_sale_dlep-good.
          clear lv_timestamp_utc.
          get time stamp field lv_timestamp_utc.
          convert date '20701231'
                  time '185900'
                  into time stamp lv_timestamp_utc_l time zone 'UTC'.
          READ TABLE ls_out-mt_ch_sale_dlep-good INDEX 1 ASSIGNING FIELD-SYMBOL(<ls_good>).
          do 3 times.
            lv_index = sy-index.
               insert value #(  begin_date = lv_timestamp_utc "lv_utc_formatted
                                end_date = lv_timestamp_utc_l
                                numberprice = lv_index
                                department-number = ls_mara-zzdepsale
                                price = '0.00'
                                currency = 'RUB'
                                deleted = 'X')
             into table <ls_good>-price_entry.
          enddo.
          <ls_good>-measure_type-name = lv_name.
          <ls_good>-measure_type-id = lv_id.
* Отправку пока закомментируем
          if lines( ls_out-mt_ch_sale_dlep-good ) > 0.
            try.
              create object lo_proxy.
              lo_proxy->SI_CH_SALE_DEP_ASYNC_OUT( ls_out ).
            catch cx_root into data(lo_err).
              message 'Отправка неудачна'(m03) type 'I'.
              return.
            endtry.
            commit work and wait.
            "message |{ 'Отправлено записей'(m04) } { lines( ls_out-mt_ch_sale_dlep-good ) }| TYPE 'I'.
          endif.
* Формируем и отправляем цены с новым отделом
          clear ls_out.
          loop at lt_a071vk into data(ls_act)
            group by ls_act-werks
            without members
            assigning field-symbol(<lv_werks>).
            insert value #( shop_indices = <lv_werks>
                          namegood = ls_mara-maktx
                          price_entry = value zdt_ch_sale_dep_price_entr_tab( )
                          measure_type = value zdt_ch_sale_dep_measure_type( )
                          marking_of_the_good = ls_mara-zzsetcode )
            into ls_out-mt_ch_sale_dlep-good index 1.
            READ TABLE ls_out-mt_ch_sale_dlep-good index 1 ASSIGNING FIELD-SYMBOL(<ls_good_pr>).
            clear lv_timestamp_utc.
            get time stamp field lv_timestamp_utc.
            loop at lt_a071vk into data(ls_prices) where werks = <lv_werks>.
              lv_datbi = ls_prices-datbi.
              if lv_datbi > '20701231'.
                lv_datbi = '20701231'.
              endif.
              convert date lv_datbi
                  time '185900'
                  into time stamp lv_timestamp_utc_l time zone 'UTC'.
              case ls_prices-kschl.
                when 'VKP0'.
                  lv_numberprice = 1.
                when 'VKA0'.
                  lv_numberprice = 2.
              endcase.
              lv_price = ls_prices-kbetr.
              condense lv_price no-gaps.
              insert value #(  begin_date = lv_timestamp_utc "lv_utc_formatted
                                end_date = lv_timestamp_utc_l
                                numberprice = lv_numberprice
                                department-number = new_zzdeps
                                price = lv_price
                                currency = 'RUB')
                    into table <ls_good_pr>-price_entry.
            endloop.
            <ls_good_pr>-measure_type-name = lv_name.
            <ls_good_pr>-measure_type-id = lv_id.
            UNASSIGN <ls_good_pr>.
          endloop.
* Отправку пока закомментируем
          if lines( ls_out-mt_ch_sale_dlep-good ) > 0.
            try.
              create object lo_proxy.
              lo_proxy->SI_CH_SALE_DEP_ASYNC_OUT( ls_out ).
            catch cx_root into data(lo_err1).
              message 'Отправка неудачна'(m03) type 'I'.
              return.
            endtry.
            commit work and wait.
            message |{ 'Отправлено записей'(m04) } { lines( ls_out-mt_ch_sale_dlep-good ) }| TYPE 'I'.
          endif.
          select single * from mara into @ls_cmara
            where matnr eq @p_matnr.
            if sy-subrc = 0.
              ls_cmara-zzdepsale = n_zzdeps.
              modify mara from ls_cmara.
              if sy-subrc = 0.
                commit work.
              endif.
            endif.
        endif.
       endif.
        "message |Нажата кнопка Выполнить| type 'I'.
        p_zzdeps = ''.
        lv_show_block2 = abap_false.
        lv_show_block3 = abap_false.
      when 'CANCEL'.
        "message |Нажата кнопка Отменить| type 'I'.
        p_zzdeps = ''.
        lv_show_block3 = abap_false.
    endcase.
