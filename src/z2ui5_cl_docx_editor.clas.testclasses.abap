CLASS ltcl_app DEFINITION DEFERRED.
CLASS z2ui5_cl_docx_editor DEFINITION LOCAL FRIENDS ltcl_app.

CLASS ltcl_app DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS example FOR TESTING.
    METHODS quotation FOR TESTING.
    METHODS reject_complex FOR TESTING.
    METHODS delivery_keeps_fields FOR TESTING.
ENDCLASS.

CLASS ltcl_app IMPLEMENTATION.
  METHOD example.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->example( ).
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_not_initial( app->mv_status ).
    cl_abap_unit_assert=>assert_equals( act = lines( app->mt_fields ) exp = 3 ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*4711*Alex Miller*Dock 4*` ).
    app->mt_fields[ name = `CUSTOMER` ]-value = `A & B`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*A & B*` ).
  ENDMETHOD.
  METHOD quotation.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    DATA(doc) = zabapdoc_cl_adoc_docx=>create( ).
    doc->paragraph( `{COMPANY}` ).
    doc->paragraph( `{#T_ITEMS}` ).
    doc->paragraph( `{NAME}` ).
    doc->paragraph( `{/T_ITEMS}` ).
    app->template = doc->render( ).
    app->mv_rows = `10;Blue paper;1 box;5.00`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*Blue paper*` ).
  ENDMETHOD.
  METHOD reject_complex.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->template = zabapdoc_cl_adoc_docx_demo=>template( ).
    app->refresh( ).
    cl_abap_unit_assert=>assert_initial( app->document ).
    cl_abap_unit_assert=>assert_equals( act = app->mv_type exp = `Error` ).
    app->mv_delivery = abap_true.
    app->mv_customer = `Studio customer`.
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*Studio customer*` ).
  ENDMETHOD.
  METHOD delivery_keeps_fields.
    " Delivery data for a template that does not take them: the values typed for it stay.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->example( ).
    app->mt_fields[ name = `CUSTOMER` ]-value = `Robin Smith`.
    app->mv_delivery = abap_true.
    TRY.
        app->refresh( ).
        cl_abap_unit_assert=>fail( ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.
    app->mv_delivery = abap_false.
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_equals( act = app->mv_type exp = `Success` ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*Robin Smith*` ).
  ENDMETHOD.
ENDCLASS.
