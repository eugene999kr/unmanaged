CLASS ycl_travel_aux DEFINITION
  PUBLIC
  INHERITING FROM cl_abap_behv
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    CLASS-METHODS get_cause_from_message
      IMPORTING
        msgid             TYPE symsgid
        msgno             TYPE symsgno
        is_dependent      TYPE abap_boolean DEFAULT abap_false
      RETURNING
        VALUE(fail_cause) TYPE if_abap_behv=>t_fail_cause.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ycl_travel_aux IMPLEMENTATION.
  METHOD get_cause_from_message.

* def에서는 =>t_fail_cause라고 쓰고, 여기서는 =>cause라고 쓴 것은
* types: begin of enum t_fail_cause structure cause, 이렇게 선언한 enumerate type을 쓸때, type선언은 t_fail_cause로 하고
* 실제 변수는 structure cause로 선언한 구조의 element처럼 사용하는 것이다.
    fail_cause = if_abap_behv=>cause-unspecific.

    IF msgid = '/DMO/CM_FLIGHT_LEGAC'.
      CASE msgno.
        WHEN '009'  "Travel Key initial
          OR '016'  "Travel does not exist
          OR '017'.  "Booking does not exist
          IF is_dependent = abap_true.
            fail_cause = if_abap_behv=>cause-dependency.
          ELSE.
            fail_cause = if_abap_behv=>cause-not_found.
          ENDIF.
        WHEN '032'. "Travel is locked by
          fail_cause = if_abap_behv=>cause-locked.
        WHEN '046'. "You are not authorized
          fail_cause = if_abap_behv=>cause-unauthorized.
      ENDCASE.

    ENDIF.


  ENDMETHOD.

ENDCLASS.
