CLASS lhc_Travel DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Travel RESULT result.

    METHODS create FOR MODIFY
      IMPORTING entities FOR CREATE Travel.

    METHODS update FOR MODIFY
      IMPORTING entities FOR UPDATE Travel.

    METHODS delete FOR MODIFY
      IMPORTING keys FOR DELETE Travel.

    METHODS read FOR READ
      IMPORTING keys FOR READ Travel RESULT result.

    METHODS lock FOR LOCK
      IMPORTING keys FOR LOCK Travel.

    METHODS rba_Booking FOR READ
      IMPORTING keys_rba FOR READ Travel\_Booking FULL result_requested RESULT result LINK association_links.

    METHODS cba_Booking FOR MODIFY
      IMPORTING entities_cba FOR CREATE Travel\_Booking.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR Travel RESULT result.

    TYPES :tt_failed   TYPE TABLE FOR FAILED EARLY yi_traval_eug_u\\travel,
           tt_reported TYPE TABLE FOR REPORTED EARLY yi_traval_eug_u\\travel.

    METHODS map_messages
      IMPORTING
        cid          TYPE abp_behv_cid OPTIONAL
        travel_id    TYPE /dmo/travel_id OPTIONAL
        messages     TYPE /dmo/t_message
      EXPORTING
        failed_added TYPE abap_boolean
      CHANGING
        failed       TYPE tt_failed
        reported     TYPE tt_reported.

    TYPES tt_booking_failed   TYPE TABLE FOR FAILED   yi_booking_eug_u.
    TYPES tt_booking_reported TYPE TABLE FOR REPORTED yi_booking_eug_u.

    METHODS map_messages_assoc_to_booking

      IMPORTING
        cid          TYPE string
        is_dependend TYPE abap_bool       DEFAULT  abap_false
        messages     TYPE /dmo/t_message
      EXPORTING
        failed_added TYPE abap_bool
      CHANGING
        failed       TYPE tt_booking_failed
        reported     TYPE tt_booking_reported.

ENDCLASS.

CLASS lhc_Travel IMPLEMENTATION.

  METHOD get_global_authorizations.
  ENDMETHOD.

  METHOD create.
    DATA: ls_travel     TYPE /dmo/travel,
          ls_travel_out TYPE /dmo/travel,
          lt_messages   TYPE /dmo/t_message.

    LOOP AT entities INTO DATA(ls_entity).

* using control을 사용하면 %control 에 X 된 값만 대상으로한다.
* update에서는 using control 없이 사용하는데, 이때는 모든 필드들이 대상이되는데, %control에 있는 동일 이름의 boolean type 변수도 대상이 되는데,
* corresponding은 name 뿐 아니라 type도 같이 보게 된다. 그래서 type까지 같은 것만 들어간다.
      ls_travel = CORRESPONDING #( ls_entity MAPPING FROM ENTITY USING CONTROL ).

      CALL FUNCTION '/DMO/FLIGHT_TRAVEL_CREATE'
        EXPORTING
          is_travel         = CORRESPONDING /dmo/s_travel_in( ls_travel )
*         it_booking        =
*         it_booking_supplement =
          iv_numbering_mode = /dmo/if_flight_legacy=>numbering_mode-late
        IMPORTING
          es_travel         = ls_travel_out
*         et_booking        =
*         et_booking_supplement =
          et_messages       = lt_messages.


      map_messages(
        EXPORTING
        cid = ls_entity-%cid
        messages = lt_messages
        IMPORTING
        failed_added = DATA(lv_failed_added)
        CHANGING
        failed = failed-travel
        reported = reported-travel
       ).

      IF lv_failed_added = abap_false.
        INSERT VALUE #( %cid = ls_entity-%cid
                        TravelId = ls_travel_out-travel_id
         ) INTO TABLE mapped-travel.

      ENDIF.

    ENDLOOP.

  ENDMETHOD.

  METHOD update.

    DATA:ls_travel_in TYPE /dmo/travel,
         ls_travelx   TYPE /dmo/s_travel_inx,
         lt_messages  TYPE /dmo/t_message.

    LOOP AT entities ASSIGNING FIELD-SYMBOL(<travel_update>).

      ls_travel_in = CORRESPONDING #( <travel_update> MAPPING FROM ENTITY ).
      ls_travelx-travel_id = <travel_update>-TravelID.
* _intx에는 boolean이고 <travel_update>에는 같은 이름으로 일반 필드도 있고 boolean도 있지만
* corresponding은 name과 type을 같이 본다.
      ls_travelx-_intx = CORRESPONDING #( <travel_update> MAPPING FROM ENTITY ).

      CALL FUNCTION '/DMO/FLIGHT_TRAVEL_UPDATE'
        EXPORTING
          is_travel   = CORRESPONDING /dmo/s_travel_in( ls_travel_in )
          is_travelx  = ls_travelx
*         it_booking  =
*         it_bookingx =
*         it_booking_supplement  =
*         it_booking_supplementx =
        IMPORTING
*         es_travel   =
*         et_booking  =
*         et_booking_supplement  =
          et_messages = lt_messages.

      map_messages( EXPORTING cid = <travel_update>-%cid_ref
                               travel_id = <travel_update>-TravelID
                               messages = lt_messages
                     CHANGING failed = failed-travel
                              reported = reported-travel

       ).

    ENDLOOP.

  ENDMETHOD.

  METHOD delete.
    DATA: lt_messages TYPE /dmo/t_message.

    LOOP AT keys ASSIGNING FIELD-SYMBOL(<ls_keys>).

      CALL FUNCTION '/DMO/FLIGHT_TRAVEL_DELETE'
        EXPORTING
          iv_travel_id = <ls_keys>-TravelID
        IMPORTING
          et_messages  = lt_messages.

      map_messages(
          EXPORTING cid = <ls_keys>-%cid_ref
                    travel_id = <ls_keys>-TravelID
                    messages = lt_messages
           CHANGING failed = failed-travel
                    reported = reported-travel

           ).

    ENDLOOP.

  ENDMETHOD.

  METHOD read.
    DATA: ls_travel_out TYPE /dmo/travel,
          lt_messages   TYPE /dmo/t_message.
* 처음에 go를 클릭한다고 해서 여기 오지 않는다. 그것은 db에서 직접 읽고, 여기의 read는 transactional buffer에서 읽을때만 사용한다.
* etag을 쓰면 read가 호출된다. consumption에서 etag을 사용한다고 해야 service def에서 그걸 쓰기때문에 적용된다.
* etag을 쓰기전에 edit 하고 저장하면 lock만 호출되는데, use etag을 하면 lock전에 read가 호출된다.
* etag을 쓰고 read에 아무런 내용이 없으면 덤프 발생함. 내부적으로 etag정보를 찾는데 읽지 않았으므로

    LOOP AT keys ASSIGNING FIELD-SYMBOL(<ls_keys>) GROUP BY <ls_keys>-%tky.

      CALL FUNCTION '/DMO/FLIGHT_TRAVEL_READ'
        EXPORTING
          iv_travel_id = <ls_keys>-TravelID
*         iv_include_buffer     = abap_true
        IMPORTING
          es_travel    = ls_travel_out
*         et_booking   =
*         et_booking_supplement =
          et_messages  = lt_messages.

      map_messages( EXPORTING
                      travel_id = <ls_keys>-TravelID
                      messages = lt_messages
                      IMPORTING
                      failed_added = DATA(failed_added)
                      CHANGING
                      failed = failed-travel
                      reported = reported-travel

       ).

      IF failed_added = abap_false.
        INSERT CORRESPONDING #( ls_travel_out MAPPING TO ENTITY ) INTO TABLE result.
      ENDIF.

    ENDLOOP.

  ENDMETHOD.

  METHOD lock.
* /dmo/travel이름의 lock object의 enque를 cloud에서는 사용할 수 없다.
* language version을 보려면 package를 열어서 property를 보면 된다. btp, cloud에서는 그 함수 사용못함

    TRY.
        DATA(lr_lock) = cl_abap_lock_object_factory=>get_instance( iv_name = '/DMO/ETRAVEL' ).
      CATCH cx_abap_lock_failure INTO DATA(lo_lock_fail).
        "handle exception
        RAISE SHORTDUMP lo_lock_fail.
    ENDTRY.

    LOOP AT keys ASSIGNING FIELD-SYMBOL(<ls_keys>).

      TRY.
          lr_lock->enqueue(
*        it_table_mode =
            it_parameter  = VALUE #( ( name = 'TRAVEL_ID' value = REF #( <ls_keys>-travelid ) ) )
*        _scope        =
*        _wait         =
          ).
        CATCH cx_abap_foreign_lock INTO DATA(lr_fo_lock).
          map_messages( EXPORTING travel_id = <ls_keys>-TravelID
                                  messages = VALUE #( ( msgid = '/DMO/CM_FLIGHT_LEGAC'
                                                        msgty = 'E'
                                                        msgno = '032'
                                                        msgv1 = <ls_keys>-TravelID
                                                        msgv2 = lr_fo_lock->user_name
                                   ) )  "Travel &1 is locked by &2
            CHANGING failed = failed-travel
                      reported = reported-travel

          ).

        CATCH cx_abap_lock_failure INTO lo_lock_fail.
          "handle exception
      ENDTRY.
*      CATCH cx_abap_foreign_lock.
*      CATCH cx_abap_lock_failure.

    ENDLOOP.

* class의 it_parameter-name에는 lock object인 /dmo/etravel의 lock parameter를 보고 거기있는 이름을 써야함
* class의 lock method를 먼저 쓰고 ctl+1을 클릭하면 surround by 로 try catch를 자동으로 채워준다 .
  ENDMETHOD.

  METHOD rba_Booking.
* 실제 fiori에서 호출될 일은 없지만, eml statement로 다른 class에서 바로 호출할 수 있다.

    DATA: travel_out  TYPE /dmo/travel,
          booking_out TYPE /dmo/t_booking,
          ls_booking  LIKE LINE OF result,
          messages    TYPE /dmo/t_message.


    LOOP AT keys_rba ASSIGNING FIELD-SYMBOL(<travel_rba>) GROUP BY <travel_rba>-TravelID.

      CALL FUNCTION '/DMO/FLIGHT_TRAVEL_READ'
        EXPORTING
          iv_travel_id = <travel_rba>-travelid
        IMPORTING
          es_travel    = travel_out
          et_booking   = booking_out
          et_messages  = messages.

      map_messages(
          EXPORTING
            travel_id        = <travel_rba>-TravelID
            messages         = messages
            IMPORTING
            failed_added = DATA(failed_added)
          CHANGING
            failed           = failed-travel
            reported         = reported-travel
        ).

      IF failed_added = abap_false.
        LOOP AT booking_out ASSIGNING FIELD-SYMBOL(<booking>).

          INSERT VALUE #( source-%tky = <travel_rba>-%tky
                          target-%tky = VALUE #( travelid = <booking>-travel_id
                                                 bookingid = <booking>-booking_id
                                        )
           ) INTO TABLE association_links.

          IF result_requested = abap_true.
            " mapping to 는 a non-BDEF derived type 을   RAP output derived type으로 변경하는것인데, behav def에서 매핑이 되어있어야 한다.
            " mapping from은 반대인 경우 쓰인다.
            ls_booking = CORRESPONDING #( <booking> MAPPING TO ENTITY ).
            INSERT ls_booking INTO TABLE result.
          ENDIF.

        ENDLOOP.

      ENDIF.

    ENDLOOP.

    SORT association_links BY target ASCENDING.
    DELETE ADJACENT DUPLICATES FROM association_links COMPARING ALL FIELDS.

    SORT result BY %tky ASCENDING.
    DELETE ADJACENT DUPLICATES FROM result COMPARING ALL FIELDS.

  ENDMETHOD.

  METHOD cba_Booking.

    DATA: travelid        TYPE /dmo/travel_id,
          booking_old     TYPE /dmo/t_booking,
          ls_booking      TYPE /dmo/booking,
          messages        TYPE /dmo/t_message,
          last_booking_id TYPE /dmo/booking_id VALUE 0.
* booking자체에는 create가 없고, cba가 있다.

    LOOP AT entities_cba ASSIGNING FIELD-SYMBOL(<travel>).

      travelid = <travel>-TravelID.
      CALL FUNCTION '/DMO/FLIGHT_TRAVEL_READ'
        EXPORTING
          iv_travel_id = travelid
*         iv_include_buffer     = abap_true
        IMPORTING
*         es_travel    =
          et_booking   = booking_old
*         et_booking_supplement =
          et_messages  = messages.

      map_messages( EXPORTING cid = <travel>-%cid_ref
                              travel_id = <travel>-TravelID
                              messages = messages
                        IMPORTING failed_added = DATA(failed_added)
                        CHANGING  failed = failed-travel
                                  reported = reported-travel
       ).

* travel이 오류가 있으면 failed-travel, reported-travel에만 값을 넣지 않고 booking에도 넣어주어야한다.
* cba이므로 entities_cba-%target에 booking관련 내용이 있다.
      IF failed_added = abap_true.
        LOOP AT <travel>-%target ASSIGNING FIELD-SYMBOL(<booking>).

          map_messages_assoc_to_booking(  "fail reported에 mapping하는 것의 booking에 적용하되, travel에서 호출하는 것이어서 조금 다르다.
            EXPORTING                     "booking에는 자체적인 map_messages가 있다. 거기에는 depended가 없다.
            cid = <booking>-%cid
            is_dependend = abap_true
            messages = messages
            CHANGING
            failed = failed-booking
            reported = reported-booking
           ).


        ENDLOOP.

      ELSE.


        last_booking_id = VALUE #( booking_old[ lines( booking_old ) ]-booking_id OPTIONAL ).
* using control을 사용하면 %control 에 X 된 값만 대상으로한다.
        LOOP AT <travel>-%target ASSIGNING FIELD-SYMBOL(<booking_create>).
          ls_booking = CORRESPONDING #( <booking_create> MAPPING FROM ENTITY USING CONTROL ).

          last_booking_id += 1.
          ls_booking-booking_id = last_booking_id.

          CALL FUNCTION '/DMO/FLIGHT_TRAVEL_UPDATE'
            EXPORTING
              is_travel   = VALUE /dmo/s_travel_in( travel_id = travelid )
              is_travelx  = VALUE /dmo/s_travel_inx( travel_id = travelid )
              it_booking  = VALUE /dmo/t_booking_in( ( CORRESPONDING #( ls_booking ) ) )
              it_bookingx = VALUE /dmo/t_booking_inx( (
                                   booking_id = ls_booking-booking_id
                                   action_code = /dmo/if_flight_legacy=>action_code-create
                                 ) )
            IMPORTING
              et_messages = messages.


          map_messages_assoc_to_booking(
            EXPORTING
               cid = <booking_create>-%cid
               messages = messages
            IMPORTING
               failed_added = failed_added
            CHANGING
               failed = failed-booking
               reported = reported-booking

          ).

          IF failed_added = abap_false.
            INSERT VALUE #( %cid = <booking_create>-%cid
                            travelid = travelid
                            bookingid = ls_booking-booking_id
             ) INTO TABLE mapped-booking.

          ENDIF.

        ENDLOOP.

      ENDIF.

    ENDLOOP.

  ENDMETHOD.

  METHOD get_instance_features.

* feature control을 지정하면 이 read entities를 f5하면 read method로 넘어감. transactional buffer에 아직 data가 없기때문임.
* 결국 feature control을 하려면 read를 implementation해야함 .
    READ ENTITIES OF yi_traval_eug_u IN LOCAL MODE
    ENTITY Travel
    FIELDS ( TravelID Status )
    WITH CORRESPONDING #( keys )
    RESULT DATA(travel_read_results)
    FAILED failed.

    result = VALUE #( FOR travel_read_result IN travel_read_results (
         %tky = travel_read_result-%tky
         %assoc-_Booking = COND #( WHEN travel_read_result-Status = 'B' OR
                                        travel_read_result-Status = 'X'
                                   THEN if_abap_behv=>fc-o-disabled
                                   ELSE if_abap_behv=>fc-o-enabled )
     ) ).

  ENDMETHOD.


  METHOD map_messages.

    failed_added = abap_false.
    LOOP AT messages INTO DATA(ls_message).

      IF ls_message-msgty = 'E' OR ls_message-msgty = 'A'.

* 여기서의 failed는 create method의 failed-travel이고, 그 구조안에 %fail이 있는데, 그 type이 if_abap_behv=>t_failinfo 이다.
* 선언된 것은 enum type이고, 그 것을 쓸때는 cause를 사용하는데, enum value를 쓸때는 =>cause-unspecific. 이렇게 쓰지만,
* 실제 값을 넣어줄때는 cause에 바로 받는다. 이렇게 하면 cause-unspecific 혹은 다른 값을 받게 되는 것이고, enum은 나열한 값 중 한개만 받는 개념이다.
* cause는 structure라기 보다는 여러값을 받는 대표이름이고, 쓰는 방식은 이렇게 한다.
        APPEND VALUE #( %cid = cid
                        travelid =  travel_id
                        %fail-cause = ycl_travel_aux=>get_cause_from_message(
                                        msgid        = ls_message-msgid
                                        msgno        = ls_message-msgno
*                                        is_dependent = abap_false
                                      )
         ) TO failed.
        failed_added = abap_true.
      ENDIF.

      reported = VALUE #( ( %cid = cid             "create에서는 cid가 필수지만, update에서는 travelid가 필요하므로 parameter 에 추가한다.
                            travelid =  travel_id  "create에서는 travelid값이 없고, update에서는 있다.
                            %msg = new_message(
                                     id       = ls_message-msgid
                                     number   = ls_message-msgno
                                     severity = if_abap_behv_message=>severity-error
                                     v1       = ls_message-msgv1
                                     v2       = ls_message-msgv2
                                     v3       = ls_message-msgv3
                                     v4       = ls_message-msgv4
                                   )

       ) ).

    ENDLOOP.

  ENDMETHOD.

  METHOD map_messages_assoc_to_booking.

    ASSERT cid IS NOT INITIAL.
    failed_added = abap_false.

    LOOP AT messages INTO DATA(message).
      IF message-msgty = 'E' OR message-msgty = 'A'.

        APPEND VALUE #( %cid = cid
                      %fail-cause =  ycl_travel_aux=>get_cause_from_message(
                                       msgid        = message-msgid
                                       msgno        = message-msgno
                                       is_dependent = is_dependend
                                     )
         ) TO failed.

        APPEND VALUE #( %cid = cid
                        %msg = new_message(
                                 id       = message-msgid
                                 number   = message-msgno
                                 severity = if_abap_behv_message=>severity-error
                                 v1       = message-msgv1
                                 v2       = message-msgv2
                                 v3       = message-msgv3
                                 v4       = message-msgv4
                               )
        ) TO reported.

      ENDIF.

    ENDLOOP.


  ENDMETHOD.

ENDCLASS.
